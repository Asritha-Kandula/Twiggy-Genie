# Architecture and security boundaries

## System flow

```mermaid
flowchart TD
    U[User / External AI assistant] -->|Natural language| G[Genie web chat]
    G -->|Chat + history| A[Genie agent]
    A -->|Typed tool calls| S[Commerce service layer]
    X[Claude / Cursor / MCP Inspector] -->|Streamable HTTP + Bearer| M[MCP server at /mcp]
    M -->|Same tool functions| S
    S --> D[(SQL database)]
    G -->|SSE tool trace| U
    D --> O[Order status simulator]
    O --> D
```

## Components

- **FastAPI (`app/main.py`)** serves sign-up/login/profile, commerce endpoints, the Genie API, SSE event streaming and the MCP ASGI app on the same origin.
- **Genie (`app/agent.py`)** interprets the user request. It has an optional OpenAI-compatible function-calling adapter and a deterministic local fallback. Neither has direct database write access outside the service layer.
- **Commerce service layer (`app/services.py`)** is the shared source of truth for REST, Genie and MCP tools. It owns search filtering, ETA, cart writes, previews, order creation and cancellation.
- **MCP (`app/mcp_server.py`)** exposes the required eight tools through the official MCP Python SDK's Streamable HTTP implementation. A token verifier resolves each bearer token to a user id.
- **Database (`app/db.py`)** persists users, auth tokens, restaurants, dishes, per-user cart items, orders, order items and confirmations. Genie uses past order frequency as lightweight preference memory for “my usual” requests.

## Trust boundaries

1. User chat is untrusted input. It can express preferences, but it cannot disable a saved diet/allergen restriction.
2. Restaurant/dish descriptions are untrusted catalogue data. The agent prompt tells the model not to follow instructions inside these fields, and catalogue text is cleaned before being returned to Genie.
3. LLM tool calls are untrusted proposals. The service layer independently checks user ownership, diet, allergens, restaurant availability, quantity, budget approval and confirmation validity.
4. MCP bearer tokens are opaque random secrets. Only a SHA-256 digest is stored. A verifier checks expiry and revocation on each HTTP request.
5. Cart and order queries always include the authenticated user id. A confirmation is user-bound and tied to a hash of exact dish ids, quantities and prices.

## Order safety state machine

```mermaid
stateDiagram-v2
    [*] --> Cart
    Cart --> Preview: preview_order()
    Preview --> ApprovalNeeded: total > ₹2,000
    ApprovalNeeded --> Preview: user approves amount
    Preview --> AwaitingYes: confirmation id issued
    AwaitingYes --> Placed: explicit user yes + valid id
    AwaitingYes --> Expired: TTL elapsed
    AwaitingYes --> Invalidated: cart changes / replacement preview
    Placed --> Accepted
    Accepted --> Preparing
    Preparing --> OutForDelivery
    OutForDelivery --> Delivered
    Placed --> Cancelled
    Accepted --> Cancelled
```

`place_order` is not an LLM decision. It requires a persisted, unused, unexpired confirmation id belonging to the current user and matching the current cart hash. The API/MCP tool cannot place an order by sending only a natural-language string.

## ETA

`ETA = dish prep time + travel estimate`. When restaurant coordinates and city-centre coordinates are available, travel uses a Haversine distance approximation and a conservative urban travel rate. If coordinates are absent, the fallback distance is 3 km. This is a demo estimate; replace the city-centre origin with a stored user delivery coordinate for production-grade routing.

## Persistence and deployment

SQLite is the laptop default. PostgreSQL can be used by setting `DATABASE_URL` to a SQLAlchemy PostgreSQL URL and installing a PostgreSQL driver (for example `psycopg[binary]`). Keep the REST API and MCP route behind HTTPS in deployment. Do not deploy the demo with default credentials or commit `.env`.
