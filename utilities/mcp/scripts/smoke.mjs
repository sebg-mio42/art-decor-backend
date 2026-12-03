import { spawn } from "node:child_process";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = dirname(fileURLToPath(import.meta.url));
const server = resolve(__dirname, "..", "server.mjs");
const child = spawn(process.execPath, [server], {
  env: {
    ...process.env,
    MCP_DEFINITION:
      process.env.MCP_DEFINITION ||
      "/Users/ahenket/Development/Bitbucket/art-decor-backend-existdb5/utilities/mcp/mcp.json"
  },
  stdio: ["pipe", "pipe", "inherit"]
});

let output = "";
child.stdout.setEncoding("utf8");
child.stdout.on("data", (chunk) => {
  output += chunk;
});

child.stdin.write(
  `${JSON.stringify({
    jsonrpc: "2.0",
    id: 1,
    method: "initialize",
    params: {
      protocolVersion: "2025-06-18",
      capabilities: {},
      clientInfo: { name: "smoke", version: "0.0.0" }
    }
  })}\n`
);

child.stdin.write(
  `${JSON.stringify({
    jsonrpc: "2.0",
    method: "notifications/initialized",
    params: {}
  })}\n`
);

child.stdin.write(
  `${JSON.stringify({
    jsonrpc: "2.0",
    id: 2,
    method: "tools/list",
    params: {}
  })}\n`
);

child.stdin.end();

const exitCode = await new Promise((resolveExit) => {
  child.on("exit", resolveExit);
});

if (exitCode !== 0) {
  throw new Error(`Server exited with code ${exitCode}`);
}

const messages = output
  .trim()
  .split("\n")
  .filter(Boolean)
  .map((line) => JSON.parse(line));

const tools = messages.find((message) => message.id === 2)?.result?.tools || [];

if (!tools.some((tool) => tool.name === "list_datasets")) {
  throw new Error("tools/list did not include list_datasets");
}

console.log(`OK: ${tools.length} tools exposed`);
