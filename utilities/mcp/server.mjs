#!/usr/bin/env node
import { readFile } from "node:fs/promises";
import { existsSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { createInterface } from "node:readline";
import { createServer } from "node:http";

const __dirname = dirname(fileURLToPath(import.meta.url));
const positionalDefinition = process.argv.slice(2).find((arg) => !arg.startsWith("-"));

const definitionPath = resolve(
  process.env.MCP_DEFINITION ||
    positionalDefinition ||
    resolve(__dirname, "mcp.json")
);

const apiBaseUrl =
  process.env.ART_DECOR_API_BASE_URL ||
  "http://127.0.0.1:8877/exist/apps/api";

const timeoutMs = Number(process.env.ART_DECOR_TIMEOUT_MS || 30000);
const authToken = process.env.ART_DECOR_AUTH_TOKEN || process.env.X_AUTH_TOKEN;

let definition;
let toolsByName;

try {
  if (!existsSync(definitionPath)) {
    throw new Error(`MCP definition not found: ${definitionPath}`);
  }

  definition = JSON.parse(await readFile(definitionPath, "utf8"));
  toolsByName = new Map((definition.tools || []).map((tool) => [tool.name, tool]));
} catch (error) {
  console.error(`[art-decor-mcp] ${error.message}`);
  process.exit(1);
}

const serverInfo = {
  name: definition.server?.name || "art-decor-mcp",
  version: definition.server?.version || "0.1.0"
};

function send(message) {
  process.stdout.write(`${JSON.stringify(message)}\n`);
}

function result(id, value) {
  return { jsonrpc: "2.0", id, result: value };
}

function error(id, code, message, data) {
  return {
    jsonrpc: "2.0",
    id,
    error: data === undefined ? { code, message } : { code, message, data }
  };
}

function jsonText(value) {
  return JSON.stringify(value, null, 2);
}

function contentResult(value, isError = false) {
  return {
    content: [{ type: "text", text: jsonText(value) }],
    structuredContent: value,
    isError
  };
}

function toolError(message, details = {}) {
  return contentResult({ error: message, ...details }, true);
}

function validateArguments(tool, args) {
  const schema = tool.inputSchema || { type: "object" };
  const properties = schema.properties || {};
  const required = new Set(schema.required || []);
  const actual = args && typeof args === "object" && !Array.isArray(args) ? args : {};

  for (const key of required) {
    if (actual[key] === undefined || actual[key] === null) {
      throw new Error(`Missing required argument: ${key}`);
    }
  }

  if (schema.additionalProperties === false) {
    for (const key of Object.keys(actual)) {
      if (!Object.prototype.hasOwnProperty.call(properties, key)) {
        throw new Error(`Unknown argument for ${tool.name}: ${key}`);
      }
    }
  }

  for (const [key, value] of Object.entries(actual)) {
    if (value === undefined || value === null || !properties[key]) continue;
    validateValue(key, value, properties[key]);
  }

  return actual;
}

function validateValue(key, value, schema) {
  const type = schema.type;
  if (!type) return;

  if (type === "array") {
    if (!Array.isArray(value)) throw new Error(`Argument ${key} must be an array`);
    if (schema.items) {
      for (const item of value) validateValue(`${key}[]`, item, schema.items);
    }
    return;
  }

  if (type === "integer") {
    if (!Number.isInteger(value)) throw new Error(`Argument ${key} must be an integer`);
    return;
  }

  if (type === "number") {
    if (typeof value !== "number") throw new Error(`Argument ${key} must be a number`);
    return;
  }

  if (type === "boolean" || type === "string") {
    if (typeof value !== type) throw new Error(`Argument ${key} must be a ${type}`);
  }

  if (schema.enum && !schema.enum.includes(value)) {
    throw new Error(`Argument ${key} must be one of: ${schema.enum.join(", ")}`);
  }
}

function selectRoute(upstream, args) {
  if (!Array.isArray(upstream.routeSelection)) {
    return upstream;
  }

  for (const route of upstream.routeSelection) {
    if (routeMatches(route.when, args)) {
      return {
        ...upstream,
        ...route,
        queryMap: upstream.queryMap,
        fixedQuery: upstream.fixedQuery
      };
    }
  }

  throw new Error("No upstream route matched the provided arguments");
}

function routeMatches(condition = "", args) {
  const match = condition.match(/^([A-Za-z0-9_]+)\s+(exists|missing)$/);
  if (!match) return false;

  const [, argName, operator] = match;
  const exists = args[argName] !== undefined && args[argName] !== null && args[argName] !== "";
  return operator === "exists" ? exists : !exists;
}

function buildUrl(tool, args) {
  const upstream = selectRoute(tool.upstream || {}, args);
  const method = (upstream.method || "GET").toUpperCase();

  if (method !== "GET") {
    throw new Error(`Blocked non-read-only upstream method: ${method}`);
  }

  let path = upstream.path || "/";
  for (const [placeholder, argName] of Object.entries(upstream.pathMap || {})) {
    const value = args[argName];
    if (value === undefined || value === null || value === "") {
      throw new Error(`Missing path argument: ${argName}`);
    }
    path = path.replaceAll(`{${placeholder}}`, encodeURIComponent(String(value)));
  }

  const url = new URL(`${apiBaseUrl.replace(/\/+$/, "")}/${path.replace(/^\/+/, "")}`);
  appendQuery(url.searchParams, upstream.fixedQuery || {});
  appendMappedQuery(url.searchParams, upstream.queryMap || {}, args);
  return { method, url };
}

function appendMappedQuery(searchParams, queryMap, args) {
  for (const [queryName, argName] of Object.entries(queryMap)) {
    appendQueryValue(searchParams, queryName, args[argName]);
  }
}

function appendQuery(searchParams, query) {
  for (const [key, value] of Object.entries(query)) {
    appendQueryValue(searchParams, key, value);
  }
}

function appendQueryValue(searchParams, key, value) {
  if (value === undefined || value === null || value === "") return;

  if (Array.isArray(value)) {
    for (const item of value) appendQueryValue(searchParams, key, item);
    return;
  }

  searchParams.append(key, String(value));
}

async function callUpstream(tool, args) {
  const { method, url } = buildUrl(tool, args);
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  const headers = {
    Accept: "application/json",
    Origin: process.env.ART_DECOR_ORIGIN || url.origin
  };

  const auth = definition.upstream?.auth;
  if (authToken && auth?.type === "apiKey" && auth?.header) {
    headers[auth.header] = authToken;
  }

  try {
    const response = await fetch(url, { method, headers, signal: controller.signal });
    const text = await response.text();
    const body = parseResponseBody(text, response.headers.get("content-type"));

    if (!response.ok) {
      return toolError(`ART-DECOR API returned HTTP ${response.status}`, {
        status: response.status,
        statusText: response.statusText,
        url: url.toString(),
        body
      });
    }

    return contentResult(transformOutput(tool.output || { mode: "passthrough_json" }, body));
  } finally {
    clearTimeout(timer);
  }
}

function parseResponseBody(text, contentType = "") {
  if (!text) return null;
  if (contentType.includes("json")) return JSON.parse(text);

  try {
    return JSON.parse(text);
  } catch {
    return text;
  }
}

function transformOutput(output, body) {
  if (output.mode === "passthrough_json") {
    return body;
  }

  if (output.mode === "select") {
    return selectFields(body, output.fields || []);
  }

  if (output.mode === "transform") {
    const source = body?.value && typeof body.value === "object" ? body.value : body;
    const value = output.root ? source?.[output.root] : source;

    if (Array.isArray(value)) {
      return value.map((item) => selectFields(item, output.fields || []));
    }

    if (value && typeof value === "object") {
      return selectFields(value, output.fields || []);
    }

    return value ?? body;
  }

  return body;
}

function selectFields(source, fields) {
  if (!source || typeof source !== "object" || !fields.length) return source;

  const selected = {};
  for (const field of fields) {
    if (Object.prototype.hasOwnProperty.call(source, field)) {
      selected[field] = source[field];
    }
  }
  return selected;
}

async function handleMessage(message) {
  if (Array.isArray(message)) {
    const responses = [];
    for (const item of message) {
      const response = await handleRequest(item);
      if (response) responses.push(response);
    }
    return responses.length ? responses : undefined;
  }

  return handleRequest(message);
}

async function handleRequest(message) {
  if (!message || message.jsonrpc !== "2.0") {
    return error(null, -32600, "Invalid JSON-RPC request");
  }

  const { id, method, params = {} } = message;

  try {
    switch (method) {
      case "initialize":
        return result(id, {
          protocolVersion: params.protocolVersion || "2025-06-18",
          capabilities: {
            tools: { listChanged: false }
          },
          serverInfo,
          instructions:
            "Read-only ART-DECOR API facade. Use the listed tools to retrieve datasets, concepts, terminology artefacts and implementation guide metadata."
        });

      case "ping":
        return result(id, {});

      case "tools/list":
        return result(id, {
          tools: [...toolsByName.values()].map((tool) => ({
            name: tool.name,
            title: tool.title,
            description: tool.description,
            inputSchema: tool.inputSchema || { type: "object", properties: {} },
            annotations: { readOnlyHint: true }
          }))
        });

      case "tools/call": {
        const tool = toolsByName.get(params.name);
        if (!tool) throw new Error(`Unknown tool: ${params.name}`);

        const args = validateArguments(tool, params.arguments || {});
        const response = await callUpstream(tool, args);
        return result(id, response);
      }

      case "resources/list":
        return result(id, { resources: [] });

      case "prompts/list":
        return result(id, { prompts: [] });

      default:
        if (method?.startsWith("notifications/")) return;
        return error(id, -32601, `Method not found: ${method}`);
    }
  } catch (caught) {
    const messageText = caught instanceof Error ? caught.message : String(caught);
    if (method === "tools/call") {
      return result(id, toolError(messageText));
    }
    return error(id, -32603, messageText);
  }
}

function writeResponse(response) {
  if (!response) return;
  if (Array.isArray(response)) {
    for (const item of response) send(item);
    return;
  }
  send(response);
}

function startStdioServer() {
  const rl = createInterface({
    input: process.stdin,
    crlfDelay: Infinity
  });

  rl.on("line", async (line) => {
    const trimmed = line.trim();
    if (!trimmed) return;

    try {
      writeResponse(await handleMessage(JSON.parse(trimmed)));
    } catch (caught) {
      send(error(null, -32700, caught instanceof Error ? caught.message : String(caught)));
    }
  });
}

function startHttpServer() {
  const host = process.env.MCP_HTTP_HOST || "127.0.0.1";
  const port = Number(process.env.MCP_HTTP_PORT || process.env.PORT || 8818);
  const path = process.env.MCP_HTTP_PATH || "/mcp";

  const httpServer = createServer(async (request, response) => {
    const url = new URL(request.url || "/", `http://${request.headers.host || host}`);

    if (request.method === "OPTIONS") {
      setCorsHeaders(response);
      response.writeHead(204).end();
      return;
    }

    if (request.method === "GET" && url.pathname === "/health") {
      writeJson(response, 200, { ok: true, serverInfo });
      return;
    }

    if (url.pathname !== path) {
      writeJson(response, 404, { error: "Not found" });
      return;
    }

    if (request.method === "GET") {
      setCorsHeaders(response);
      response.writeHead(200, {
        "Content-Type": "text/event-stream; charset=utf-8",
        "Cache-Control": "no-cache, no-transform",
        Connection: "keep-alive"
      });
      response.write(": connected\n\n");

      const keepAlive = setInterval(() => {
        response.write(": keepalive\n\n");
      }, 15000);

      request.on("close", () => clearInterval(keepAlive));
      return;
    }

    if (request.method !== "POST") {
      writeJson(response, 405, { error: "Method not allowed" });
      return;
    }

    try {
      const body = await readRequestBody(request);
      const rpcResponse = await handleMessage(JSON.parse(body));

      if (!rpcResponse) {
        response.writeHead(202).end();
        return;
      }

      writeJson(response, 200, rpcResponse);
    } catch (caught) {
      writeJson(response, 400, error(null, -32700, caught instanceof Error ? caught.message : String(caught)));
    }
  });

  httpServer.listen(port, host, () => {
    console.error(`[art-decor-mcp] HTTP MCP endpoint listening at http://${host}:${port}${path}`);
  });
}

function readRequestBody(request) {
  return new Promise((resolveBody, rejectBody) => {
    let body = "";
    request.setEncoding("utf8");
    request.on("data", (chunk) => {
      body += chunk;
      if (body.length > 10 * 1024 * 1024) {
        rejectBody(new Error("Request body too large"));
        request.destroy();
      }
    });
    request.on("end", () => resolveBody(body));
    request.on("error", rejectBody);
  });
}

function setCorsHeaders(response) {
  response.setHeader("Access-Control-Allow-Origin", "*");
  response.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  response.setHeader("Access-Control-Allow-Headers", "Content-Type, Accept, Authorization, Mcp-Session-Id");
  response.setHeader("Access-Control-Expose-Headers", "Mcp-Session-Id");
}

function writeJson(response, status, body) {
  setCorsHeaders(response);
  response.writeHead(status, { "Content-Type": "application/json; charset=utf-8" });
  response.end(JSON.stringify(body));
}

if (process.argv.includes("--http")) {
  startHttpServer();
} else {
  startStdioServer();
}
