CREATE TABLE discount_checks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES businesses,
  employee_id uuid NOT NULL REFERENCES users,
  card_id uuid NOT NULL REFERENCES loyalty_cards,
  discount integer NOT NULL CHECK (discount BETWEEN 1 AND 100),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX checks_business_time ON discount_checks(business_id,created_at DESC);
CREATE INDEX sessions_expiry ON sessions(expires_at);
CREATE INDEX passes_session ON card_passes(session_digest);
CREATE INDEX passes_card_active ON card_passes(card_id) WHERE used_at IS NULL;
