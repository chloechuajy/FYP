begin;

insert into stitch_calibration
  (stitch_type_id, yarn_weight_category, hook_size_mm, yarn_per_stitch_mean, source, notes)
select st.id,
       combo.yarn_weight_category,
       combo.hook_size_mm,
       0.03 * 0.9144 * st.yarn_consumption_factor * m.multiplier,  -- metres per stitch
       'placeholder',
       'ported from v1 calculator constants; not measured'
from stitch_types st
cross join (
  select distinct yarn_weight_category, hook_size_mm
  from patterns
  where yarn_weight_category is not null and hook_size_mm is not null
  union
  select 'worsted', 3.5          -- the app's built-in sample pattern
) combo
join (values ('lace', 0.35), ('fingering', 0.5), ('sport', 0.7), ('dk', 0.85),
             ('worsted', 1.0), ('bulky', 1.4), ('super_bulky', 1.9))
     as m(category, multiplier)
  on m.category = combo.yarn_weight_category
where st.yarn_consumption_factor is not null
on conflict (stitch_type_id, yarn_weight_category, hook_size_mm) do nothing;

commit;