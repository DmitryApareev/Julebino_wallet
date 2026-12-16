ALTER TABLE businesses ADD COLUMN discount integer CHECK (discount BETWEEN 1 AND 100),
  ADD COLUMN latitude double precision CHECK (latitude BETWEEN -90 AND 90),
  ADD COLUMN longitude double precision CHECK (longitude BETWEEN -180 AND 180),
  ADD CONSTRAINT business_coordinate_pair CHECK ((latitude IS NULL) = (longitude IS NULL));
