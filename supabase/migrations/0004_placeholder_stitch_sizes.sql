-- 0004: placeholder stitch heights and widths for worsted / 3.5 mm.
-- NOT MEASURED. Replaced by the W8-W9 swatch results (set source = 'measured').
--
-- sc, inc, dec: 5.0 mm square, from Crochet 3D's sphere-calculator preset
--   "20 sts per 10 cm, worsted / aran, 3.5 mm hook", which assumes stitch and
--   row gauge are close (crochet3d.com/tools/crochet-sphere-calculator).
-- hdc, dc: sc size scaled by the height and width ratios in Gunderson's
--   Interweave swatch test (one chunky swatch per stitch):
--   hdc height x1.62, width x1.09; dc height x2.26, width x1.13.
-- For inc and dec, height/width are per stitch MADE (inc makes 2 sc);
-- yarn_per_stitch is per stitch WORKED (one inc = both of its loops).

begin;

update stitch_calibration c
set height_mm_mean = v.h,
    width_mm_mean  = v.w,
    notes = coalesce(c.notes || '; ', '') ||
            'height/width: placeholder from Crochet 3D 20 sts/10cm preset' ||
            case when v.abbr in ('hdc','dc') then ' scaled by Gunderson swatch ratios' else '' end
from stitch_types st,
     (values ('sc', 5.0, 5.0), ('inc', 5.0, 5.0), ('dec', 5.0, 5.0),
             ('hdc', 8.1, 5.4), ('dc', 11.3, 5.6)) as v(abbr, h, w)
where c.stitch_type_id = st.id
  and st.abbreviation = v.abbr
  and c.yarn_weight_category = 'worsted'
  and c.hook_size_mm = 3.5
  and c.source = 'placeholder';

commit;