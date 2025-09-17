# BitFlow Protocol – Autonomous Bitcoin Payment Orchestration

**Empowering Programmable Bitcoin Commerce via Stacks Smart Contracts**

---

## 🧾 Overview

**BitFlow** is a next-generation Bitcoin payment coordination protocol designed for secure, automated, and programmable value transfer. By leveraging the composability of **Stacks smart contracts** and the immutability of **Bitcoin’s settlement layer**, BitFlow allows developers, merchants, and decentralized applications to create time-locked, condition-based Bitcoin payment requests—fully interoperable with Bitcoin via **sBTC** (Stacks Bitcoin).

BitFlow facilitates **trust-minimized, transparent, and automated fulfillment** of payment requests, enabling new use cases in commerce, DeFi, and cross-chain coordination with powerful auditability and programmable logic baked in.

---

## 📐 System Architecture

### Layered Stack

```
              ┌────────────────────────────┐
              │   Monitoring / Analytics   │
              │  (Events, Dashboards, UIs) │
              └────────────┬───────────────┘
                           │
              ┌────────────▼────────────┐
              │     BitFlow Protocol    │
              │ (Smart Contract Layer)  │
              └────────────┬────────────┘
                           │
     ┌─────────────────────▼─────────────────────┐
     │          Stacks Blockchain Layer           │
     │  (Smart Contract Execution & State Layer)  │
     └─────────────────────┬─────────────────────┘
                           │
              ┌────────────▼────────────┐
              │     Bitcoin Layer       │
              │  (Immutable Settlement) │
              └─────────────────────────┘
```

### Core Protocol Stack

* **Stacks Smart Contracts**: Execute logic for creation, fulfillment, and cancellation of payment links.
* **sBTC (Stacks Bitcoin)**: Wrapped Bitcoin token used for atomic transfers on Stacks.
* **Bitcoin Layer**: Final settlement layer—anchoring transactions for security and trust.
* **Indexes/Maps**: Off-chain-friendly data indexing for creators, recipients, and fulfillers.

---

## 🛠️ Contract Architecture

The BitFlow Clarity smart contract includes the following major components:

### 🧩 Core Maps & State

* **`payment-links`**
  Stores individual payment requests, including metadata such as:

  * `creator`, `recipient`, `amount`
  * `state` (`pending`, `paid`, `expired`, `canceled`)
  * Timestamps and optional memos

* **Index Maps**

  * `links-by-creator`, `links-by-recipient`, `links-by-fulfiller`
  * Support portfolio, receivables, and history queries

* **Global Counters**

  * `last-id`: Latest payment link ID
  * `total-links-created`, `total-links-fulfilled`, `total-volume`: Analytics

---

## 🔁 Data Flow

### 1. **Creating a Payment Request**

* A user calls `create-payment-link(recipient, amount, expires-in, memo)`
* The contract:

  * Assigns a new unique `id`
  * Validates inputs (amount, memo, expiration)
  * Stores the payment link
  * Updates indices for creator/recipient

### 2. **Fulfilling a Payment Request**

* A third party (not the recipient) calls `fulfill-payment-link(id)`
* Contract:

  * Validates pending state and expiration
  * Calls `transfer` on `sBTC` contract
  * Marks the payment as `paid` and records the fulfiller

### 3. **Cancelling a Payment Request**

* The **creator** can call `cancel-payment-link(id)` if still pending

### 4. **Expiration Handling**

* Anyone can call `mark-expired(id)` once the block height surpasses `expires-at`
* Link is marked `expired` and becomes inactive

---

## ✅ Key Features

* 🔒 **Bitcoin-Secured Settlement**: Payments utilize sBTC, backed by Bitcoin
* ⏱️ **Time-Locked Automation**: Requests expire automatically after a set number of blocks
* 🧩 **Composable Payments**: Smart contracts can use BitFlow for embedded payments
* 👥 **Indexed Discovery**: Efficient querying by creator, recipient, or fulfiller
* 🔄 **Batch Retrieval**: Optimized endpoints for fetching multiple links

---

## ⚙️ Public Functions

| Function                                                          | Description                                         |
| ----------------------------------------------------------------- | --------------------------------------------------- |
| `create-payment-link`                                             | Create a new payment request                        |
| `fulfill-payment-link`                                            | Fulfill a pending payment and transfer sBTC         |
| `cancel-payment-link`                                             | Cancel your own pending request                     |
| `mark-expired`                                                    | Mark a payment link as expired once its time passes |
| `get-payment-link`                                                | Fetch full metadata for a specific ID               |
| `get-creator-links`, `get-recipient-links`, `get-fulfiller-links` | Get associated payment link IDs                     |
| `get-last-id`, `get-protocol-stats`                               | Protocol metrics                                    |
| `get-multiple-links`, `get-links-batch`                           | Optimized batch querying                            |

---

## 🧪 Events

All core actions emit structured events:

* `payment-link-created`
* `payment-link-fulfilled`
* `payment-link-canceled`
* `payment-link-expired`

These are useful for off-chain monitoring, analytics, and dashboards.

---

## 🚨 Error Codes

| Code                                                                                  | Meaning                                                                                                             |
| ------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| `u100`–`u110`                                                                         | Covers tag reuse, unauthorized access, self-payment, insufficient funds, invalid recipient, expiration issues, etc. |
| Validations ensure protocol integrity, user safety, and consistent state transitions. |                                                                                                                     |

---

## 🔐 Security Considerations

* **Self-payment Protection**: Prevents creator from fulfilling their own request
* **Expiration Checks**: Prevent double spending after expiration
* **Indexed Limits**: Caps on list size prevent state bloat
* **Amount & Memo Validation**: Enforces minimum values and non-empty memos
* **Safe Transfers**: Uses `try!` with `contract-call?` to sBTC for atomic execution

---

## 📈 Use Cases

* 🔁 **Recurring or scheduled payments**
* 🛒 **Trust-minimized merchant payments**
* 💼 **Freelancer or service payouts**
* 📦 **DeFi protocol fee routing**
* ⚖️ **Escrow-like automation with expiration logic**

---

## 📚 Developer Notes

* Contract assumes the **official sBTC contract** is deployed at:

  ```clojure
  ST1F7QA2MDF17S807EPA36TSS8AMEFY4KA9TVGWXT.sbtc-token
  ```

* Expiration logic is block-based (10 min intervals). Max expiration is **\~30 days**.

* Off-chain services can poll events or call `get-link-status(id)` for active monitoring.

---

## 🧱 Future Extensions

* 🔗 **sBTC transaction hash capture**
* 🪙 **Multi-token support** (via SIP-010 interface)
* ⚖️ **Arbitration hooks or dispute modules**
* 📤 **Off-chain webhook integrations for fulfillment triggers**
* 🧾 **Invoice PDF generation from link metadata**

---

## 🔗 License & Contribution

This smart contract is MIT-licensed and welcomes contributions.
For audits, suggestions, or pull requests, open an issue or contact the protocol maintainers.

---

**Built on Stacks. Settled on Bitcoin. Engineered for trustless payments.**
