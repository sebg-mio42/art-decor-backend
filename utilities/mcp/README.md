# ART-DECOR MCP server

Dependency-vrije stdio MCP-server voor de read-only toolsubset in `mcp.json`.

## Starten

Stdio transport voor lokale MCP-clients zoals Codex:

```sh
cd /Users/ahenket/Development/Bitbucket/art-decor-backend-existdb5/utilities/mcp
node ./server.mjs
```

Deze modus praat MCP over stdin/stdout, dus normaal start je hem niet los in een terminal maar laat je een MCP-client hem als subprocess starten.

Streamable HTTP transport voor ChatGPT via een tunnel of remote deploy:

```sh
cd /Users/ahenket/Development/Bitbucket/art-decor-backend-existdb5/utilities/mcp
npm run start:http
```

De lokale endpoint is dan:

```text
http://127.0.0.1:8818/mcp
```

Optionele environment variables:

- `MCP_DEFINITION`: pad naar je MCP-definitie. Default is `./mcp.json` naast `server.mjs`.
- `ART_DECOR_API_BASE_URL`: default `http://127.0.0.1:8877/exist/apps/api`.
- `ART_DECOR_AUTH_TOKEN` of `X_AUTH_TOKEN`: wordt als `X-Auth-Token` meegestuurd als je API dat nodig heeft.
- `ART_DECOR_TIMEOUT_MS`: request-timeout in milliseconden. Default `30000`.
- `ART_DECOR_ORIGIN`: optionele expliciete `Origin` header. Default is de origin van de API base URL.
- `MCP_HTTP_HOST`: host voor HTTP transport. Default `127.0.0.1`.
- `MCP_HTTP_PORT` of `PORT`: poort voor HTTP transport. Default `8818`.
- `MCP_HTTP_PATH`: pad voor HTTP transport. Default `/mcp`.

## Codex koppelen

```sh
codex mcp add art-decor \
  --env ART_DECOR_API_BASE_URL=http://127.0.0.1:8877/exist/apps/api \
  -- node /Users/ahenket/Development/Bitbucket/art-decor-backend-existdb5/utilities/mcp/server.mjs
```

Controleer daarna:

```sh
codex mcp list
```

Na een herstart van Codex kun je bijvoorbeeld vragen:

```text
Gebruik de art-decor MCP server en roep list_datasets aan voor project_prefix "demo1-".
```

Als je een token nodig hebt:

```sh
codex mcp add art-decor \
  --env ART_DECOR_API_BASE_URL=http://127.0.0.1:8877/exist/apps/api \
  --env ART_DECOR_AUTH_TOKEN=... \
  -- node /Users/ahenket/Development/Bitbucket/art-decor-backend-existdb5/utilities/mcp/server.mjs
```

## ChatGPT koppelen

ChatGPT Developer Mode accepteert MCP servers via SSE of streamable HTTP. Gebruik daarvoor de HTTP-modus:

```sh
cd /Users/ahenket/Development/Bitbucket/art-decor-backend-existdb5/utilities/mcp
npm run start:http
```

ChatGPT zelf kan je lokale `127.0.0.1` niet zomaar bereiken. Gebruik daarom een veilige tunnel naar:

```text
http://127.0.0.1:8818/mcp
```

Praktische opties:

1. Gebruik deze stdio-server in Codex voor lokale ontwikkeling.
2. Gebruik een Secure MCP Tunnel of een HTTPS tunnel naar de HTTP endpoint voor ChatGPT Developer Mode.
3. Zet daar authenticatie voor, zeker als je ART-DECOR data niet publiek mag zijn.

## Smoke test

Deze test start de server, voert `initialize` en `tools/list` uit, en raakt de ART-DECOR API zelf niet.

```sh
MCP_DEFINITION=/Users/ahenket/Development/Bitbucket/art-decor-backend-existdb5/utilities/mcp/mcp.json npm run smoke
```
