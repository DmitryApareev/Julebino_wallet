CREATE TABLE users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  phone text NOT NULL UNIQUE,
  name text NOT NULL DEFAULT '',
  photo text NOT NULL DEFAULT '',
  notifications boolean NOT NULL DEFAULT true,
  role text NOT NULL DEFAULT 'customer' CHECK (role IN ('customer', 'admin'))
);

CREATE TABLE categories (
  id smallint PRIMARY KEY,
  name text NOT NULL UNIQUE
);
INSERT INTO categories VALUES
  (0,'Кафе и рестораны'), (1,'Красота и здоровье'), (2,'Магазины'),
  (3,'Спорт и фитнес'), (4,'Услуги'), (5,'Развлечения');

CREATE TABLE businesses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  mark text NOT NULL CHECK (char_length(mark) BETWEEN 1 AND 3),
  category smallint NOT NULL REFERENCES categories,
  palette smallint NOT NULL DEFAULT 0 CHECK (palette >= 0),
  description text NOT NULL,
  address text NOT NULL,
  contact text NOT NULL,
  hours text NOT NULL,
  cover text,
  photos text[] NOT NULL DEFAULT '{}',
  published boolean NOT NULL DEFAULT false
);

CREATE TABLE business_employees (
  business_id uuid REFERENCES businesses,
  user_id uuid REFERENCES users,
  role text NOT NULL CHECK (role IN ('employee', 'owner')),
  PRIMARY KEY (business_id, user_id)
);

CREATE TABLE loyalty_programs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL UNIQUE REFERENCES businesses,
  rate integer NOT NULL CHECK (rate BETWEEN 1 AND 100),
  minimum integer NOT NULL CHECK (minimum > 0),
  expires_days integer CHECK (expires_days > 0)
);
CREATE TABLE loyalty_cards (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users,
  program_id uuid NOT NULL REFERENCES loyalty_programs,
  position integer NOT NULL CHECK (position >= 0),
  UNIQUE (user_id, program_id)
);

CREATE TABLE favorites (
  user_id uuid REFERENCES users,
  business_id uuid REFERENCES businesses,
  PRIMARY KEY (user_id, business_id)
);

CREATE TABLE otp (
  phone text PRIMARY KEY,
  digest text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  window_started timestamptz NOT NULL DEFAULT now(),
  sends integer NOT NULL DEFAULT 1,
  expires_at timestamptz NOT NULL,
  attempts integer NOT NULL DEFAULT 0,
  consumed boolean NOT NULL DEFAULT false
);

CREATE TABLE sessions (
  digest text PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES users,
  expires_at timestamptz NOT NULL,
  scope text NOT NULL CHECK (scope IN ('member','staff'))
);

CREATE TABLE card_passes (
  digest text PRIMARY KEY,
  card_id uuid NOT NULL REFERENCES loyalty_cards,
  session_digest text REFERENCES sessions ON DELETE SET NULL,
  expires_at timestamptz NOT NULL,
  used_at timestamptz
);
CREATE INDEX card_passes_expiry ON card_passes (expires_at);

CREATE TABLE bonus_transactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  card_id uuid NOT NULL REFERENCES loyalty_cards,
  business_id uuid NOT NULL REFERENCES businesses,
  employee_id uuid NOT NULL REFERENCES users,
  amount integer NOT NULL CHECK (amount <> 0),
  remaining integer NOT NULL DEFAULT 0 CHECK (remaining >= 0 AND remaining <= greatest(amount, 0)),
  expires_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  idempotency_key text NOT NULL,
  fingerprint text NOT NULL,
  UNIQUE (business_id, idempotency_key)
);
CREATE INDEX bonus_card_history ON bonus_transactions (card_id, created_at DESC);

CREATE TABLE audit_logs (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  actor_id uuid NOT NULL REFERENCES users,
  business_id uuid NOT NULL REFERENCES businesses,
  transaction_id uuid NOT NULL REFERENCES bonus_transactions,
  action text NOT NULL CHECK (action IN ('earn', 'redeem')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE promotions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES businesses,
  title text NOT NULL,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL CHECK (ends_at > starts_at)
);

CREATE TABLE notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users,
  event text NOT NULL,
  data jsonb NOT NULL DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now(),
  delivered_at timestamptz
);

CREATE TABLE bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  business_id uuid NOT NULL REFERENCES businesses,
  user_id uuid NOT NULL REFERENCES users,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL CHECK (ends_at > starts_at),
  status text NOT NULL CHECK (status IN ('pending', 'confirmed', 'cancelled'))
);
