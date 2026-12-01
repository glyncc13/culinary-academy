# Notification delivery foundation

The outbox supports per-user event deduplication, bounded concurrent claims, lease ownership, retry delays and terminal states. Practical review, certificate creation and membership transitions have additive queue triggers. Verified current unpaid invoice failures are queued by the webhook. Existing records are not backfilled. The delivery worker is disabled unless explicitly enabled by its caller, and no live sender is configured.

Local verification covers branded rendering, suppression when a recipient is unavailable, retries and queue completion. A synthetic certificate notice models a timeout after the transport accepted the message. The second attempt reuses the same outbox-based idempotency key. A real provider must guarantee persistent idempotency over the retry window. The fixture does not verify any provider guarantee.

Before hosted acceptance, use synthetic records and verify queue permissions, parallel claims, stale leases and terminal retries. Resolve recipients from verified account records at delivery time, and suppress accounts that are no longer eligible. Do not log message bodies. Confirm the sender, provider idempotency, delivery and failure signals, and reconciliation of ambiguous outcomes in the isolated environment before enabling delivery.
