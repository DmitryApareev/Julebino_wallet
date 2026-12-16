BEGIN;
DELETE FROM card_passes WHERE expires_at < now();
DELETE FROM sessions WHERE expires_at < now();
DELETE FROM otp WHERE expires_at < now() AND window_started < now() - interval '1 hour';
COMMIT;
