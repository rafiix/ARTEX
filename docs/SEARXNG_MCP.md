# SearXNG search for the agent (branch `kali-toolbox`)

ARTEX v0.7.3 has no built-in SearXNG search backend (the built-in web search
supports DuckDuckGo, Brave, Tavily, Keenable and DeepSeek, and is off by
default). This overlay gives the agent web search through **your own SearXNG**
on a separate server, using a separate MCP server:
[mcp-searxng](https://github.com/ihor-sokoliuk/mcp-searxng) 2.16.0 (MIT,
npm `mcp-searxng`).

## How it is wired

```
panel (artex) --HTTP MCP--> searxng-mcp --http://searxng-relay:8080--> searxng-relay --TCP--> your SearXNG
```

- `searxng-mcp` runs mcp-searxng over Streamable HTTP (`:3000/mcp`). It is
  attached **only** to the internal Docker network `searxng-mcp`, which has no
  route to the internet or the LAN. Its only reachable peer for SearXNG is the
  relay.
- `searxng-relay` is a small TCP relay (socat) on `searxng-mcp` and on the
  default network. It forwards port 8080 to exactly one address,
  `SEARXNG_UPSTREAM_HOST:SEARXNG_UPSTREAM_PORT`, fixed when the container starts.
- The panel joins `searxng-mcp` so it can call `http://searxng-mcp:3000/mcp`.
  HTTP/SSE MCP servers are connected by the panel directly (not from task
  containers), so the per-task egress proxy and the task scope are not involved,
  and nothing has to be added to any task's scope.

Why not a stdio profile in the per-task MCP container: those containers sit on
the task's internal network and reach the network only through the task egress
proxy, which denies everything outside the task's approved scope, and blocks
private addresses unless a scope CIDR covers them. There is no global
always-allowed list for task egress, so a SearXNG on a private LAN address would
have to be approved in every task, and approving its CIDR would also open it to
the worker and every other tool of that task.

The upstream files (`docker-compose.yml`, Dockerfiles) are not modified.

## Requirements on your SearXNG

mcp-searxng reads the JSON API, which SearXNG disables by default. In your
SearXNG `settings.yml`:

```yaml
search:
  formats:
    - html
    - json
```

Restart SearXNG and check from the ARTEX host:
`curl 'http://<searxng-host>:8080/search?q=test&format=json'` should return JSON.
SearXNG must listen on an address the ARTEX host can reach (for example
`0.0.0.0`, or be published by its container). If your SearXNG sits behind HTTP
basic auth, put the credentials in `SEARXNG_URL` (see below).

## Setup

1. In `.env` set the address of your SearXNG server:

   ```sh
   SEARXNG_UPSTREAM_HOST=<searxng-host>   # IP or name, reachable from the Docker host
   SEARXNG_UPSTREAM_PORT=8080
   ```

2. Start with the overlay (together with the Kali overlay if you use it):

   ```sh
   docker compose -f docker-compose.yml -f docker-compose.kali.yml -f docker-compose.searxng.yml up -d --build
   ```

3. In the MCP management page add a server:
   - name: `searxng`
   - transport: **http** (Streamable HTTP)
   - URL: `http://searxng-mcp:3000/mcp`

   Refresh its tools, then enable it for the agents that should search
   (agent visibility settings). No runner MCP profile is needed, because this is
   not a stdio server.

Tools exposed (names as the agent sees them are prefixed `mcp__searxng__`):

| Tool | Talks to |
|---|---|
| `searxng_web_search` | your SearXNG |
| `searxng_search_suggestions` | your SearXNG |
| `searxng_instance_info` | your SearXNG (`/config`) |
| `reverse_image_search` | your SearXNG (passes the image URL to it) |
| `web_url_read` | fetches the given URL directly |

`SEARXNG_LITE_TOOLS=true` is set by default (smaller schemas for local models).

## What can leave the box

- `searxng-mcp` has no default route. Search traffic goes to the relay, and the
  relay only connects to your SearXNG. Your SearXNG then queries its engines, on
  its own server.
- `web_url_read` would fetch arbitrary pages, but from `searxng-mcp` those
  connections have nowhere to go, so the tool fails with a network error. It is
  still listed for the model.
- The relay is a plain TCP forwarder: anything that reaches `searxng-relay:8080`
  is forwarded to your SearXNG. Only containers on `searxng-mcp` (the panel and
  `searxng-mcp`) can reach it.
- Both containers run read-only, with all capabilities dropped and
  `no-new-privileges`.

## HTTPS SearXNG

The default `SEARXNG_URL=http://searxng-relay:8080` is for an HTTP SearXNG. For
HTTPS, TLS passes through the relay unchanged, so the certificate must match the
name the client uses. Give the relay a network alias with that name and point
the MCP at it, for example in `docker-compose.searxng.yml`:

```yaml
  searxng-mcp:
    environment:
      SEARXNG_URL: https://searx.example.lan:8443
  searxng-relay:
    networks:
      default:
      searxng-mcp:
        aliases:
          - searx.example.lan
```

and set `SEARXNG_UPSTREAM_PORT=8443`.

## Pins

- mcp-searxng 2.16.0: npm tarball vendored in `deploy/searxng/`, checked by
  SHA-512 at build; `dist/` is identical to a build of git tag `v2.16.0`
  (commit `4f7f181`). Dependencies from that tag's `package-lock.json`
  (`npm ci --omit=dev --ignore-scripts`).
- Base images pinned by digest: `node:22-alpine`, `alpine:3.22` (relay).
- Nothing is installed at runtime; npm is removed from the image.
