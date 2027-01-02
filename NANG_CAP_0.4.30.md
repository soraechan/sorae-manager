# 0.4.30 – Điều hành thống nhất
- Owner-only batch receive from selected seats; regular fishing or explicitly selected Live event; atomic command using existing visit/price/time validation; no auto-payment.
- Pond-wide locks stored in existing profile settings; event exclusions scoped to a managed competition. No new migration. Existing registrations/assignments retained.
- Inline event administration via shared Live component with existing permission checks; no duplicate finance button in event list. Existing finance tab remains.
- Event card on operations, seat status and ranking controls, final weighing of already reported fish via existing Live endpoint.
- Mobile picker uses five columns. Verify on deployed Discourse after rebuild; offline checks cannot compile Ember or run Rails.
