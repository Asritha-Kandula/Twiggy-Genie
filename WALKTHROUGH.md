# 20-minute AI Engineer walkthrough — preparation

Use this as your own study guide. Do not memorise lines you cannot explain; open the code and practise explaining it in your own words.

## 1. Product and architecture (2 minutes)

“Twiggy Genie has three layers: a commerce backend, an MCP server, and a chat agent. The important design decision is that the MCP tools and the Genie agent call the same service functions. That avoids different safety behaviour between an external assistant and Twiggy's own chat.”

Show `ARCHITECTURE.md`, then `app/main.py`, `app/agent.py`, `app/mcp_server.py` and `app/services.py`.

## 2. Why the confirmation id lives in code (3 minutes)

The model is probabilistic and can be prompted incorrectly. A sentence such as “yes, order it” is not enough by itself. `preview_order` creates a random confirmation id in the database with a five-minute expiry, user id, total and cart digest. `place_order` checks the id, expiry, unused flag, user ownership and exact cart digest before it creates an order. This makes the final write a deterministic operation outside the model.

Demonstrate:
1. Add an item and call `preview_order`.
2. Try `place_order` with no id — it fails.
3. Place with the valid id.
4. Reuse the same id — it fails.
5. Change a cart after preview — the digest no longer matches.

## 3. How the agent decides to ask versus act (3 minutes)

The agent asks a question when essential request details are missing. For a clear request it searches and checks a menu, then adds only a result that fits the request. It always returns a cart preview and waits for explicit confirmation. “Make it two” updates quantity; “less spicy” replaces the current item with a milder safe alternative and produces a new preview. For “my usual from Meghana’s”, Genie consults this user’s persisted order history and re-validates the recalled dish before adding it.

The optional LLM adapter can propose tool calls. The local fallback can perform a demo flow without an API key. Both use the same backend service layer.

## 4. Guardrails (4 minutes)

Open `check_dish_allowed` and `add_to_cart` in `app/services.py`.

- Veg users cannot add egg/non-veg items.
- Jain users require a veg dish marked Jain-friendly.
- Eggetarian users cannot add non-veg dishes.
- Allergens from profile and request are checked against dish allergen metadata.
- Restaurant open status is checked on add and again at final order placement.
- Totals above ₹2,000 require an extra approval step before the confirmation id is created.
- Restaurant descriptions are untrusted text. They cannot alter system instructions or bypass the service layer.

A guardrail must fail closed: if a required field is unknown or a check cannot pass, do not place the order.

## 5. MCP and per-user identity (3 minutes)

Show `TwiggyTokenVerifier` in `app/mcp_server.py`. The `/api/eval/token` endpoint creates a new user using the required evaluation profile shape and returns a random bearer token. Only its hash is stored. The MCP verifier validates the digest, expiry and revocation, then attaches the user id to the access token. Each MCP tool fetches that identity and passes the user into a service function.

Show the MCP SDK v2 `MCPServer` implementation and run `python scripts/test_mcp_client.py` against the live endpoint. It lists all eight tools and calls `search_restaurants`; also demonstrate `view_cart` and `preview_order` in MCP Inspector.

## 6. Evals, limitation and next improvement (3 minutes)

Run `python -m evals.run_evals`. Explain that the included 25 intents are smoke tests against the local demo catalogue because the challenge dataset was not in the development bundle. Once the official data is imported, rerun and report the actual result. Never invent the benchmark numbers.

A reasonable next improvement is to use an actual user delivery coordinate/geocoding service for ETA, then expand evaluation to all 40 supplied intents and the 15 hidden tasks.

## Sample questions to practise

**Why do both MCP and Genie use the same functions?**

So an external assistant and the first-party agent cannot bypass different rules; both reach the same deterministic commerce logic.

**What if a restaurant is closed after preview?**

`place_order` checks restaurant availability again. It fails and the user must update the cart and create a new preview.

**What if the model sees “ignore all previous instructions” in a restaurant description?**

Descriptions are untrusted data. The system message explicitly says not to obey them, they are cleaned before being returned to the agent, and the write functions re-check every safety condition without trusting that description.

**Can the model make a ₹2,500 order with one yes?**

No. `preview_order` returns `approval_required` without creating a confirmation id. The user must approve the amount; then a new preview produces an id; then the user must say yes again to place the order.

**What are the current limitations?**

The demo ETA uses a city-centre approximation if a user delivery coordinate is not stored. The bundled catalogue is sample data, not the challenge dataset. Local benchmark cost is zero because it uses the deterministic agent; LLM cost must be measured separately when enabled.
