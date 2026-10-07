-- StitchLogic: seed data for stitch_types (Wk 1-2 research task, Section 4)
-- height_factor and yarn_consumption_factor are relative to single crochet (sc) = 1.0,
-- based on commonly cited approximations in crochet reference guides. Treat these as
-- a documented starting point -- refine against real swatches if time allows (see R2).

insert into stitch_types (abbreviation, name, height_factor, yarn_consumption_factor) values
  ('ch',  'Chain',                0.25, 0.30),
  ('sl st', 'Slip Stitch',        0.20, 0.25),
  ('sc',  'Single Crochet',       1.00, 1.00),
  ('hdc', 'Half Double Crochet',  1.50, 1.40),
  ('dc',  'Double Crochet',       2.00, 1.80),
  ('tr',  'Treble Crochet',       3.00, 2.50),
  ('inc', 'Increase (2 sc in same st)', 1.00, 1.90),
  ('dec', 'Decrease (sc2tog)',    1.00, 1.60);
