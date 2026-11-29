-- Optional demo items and missing-item reports. Run AFTER 0002 and after you have created at least one staff account
-- (see README: promote a user to staff). Items are attributed to the first staff profile.
with s as (select id from public.profiles where role = 'staff' order by id limit 1)
insert into public.items (title, category, gate, tags, description, found_at, status, finder_id, source)
select v.title, v.category, v.gate, v.tags, v.descr, now() - v.age, 'unclaimed', s.id, 'staff'
from s, (values
  ('Black umbrella',               'umbrellas',   'g-lib',  array['black','folding'],          'Compact folding umbrella left on a reading table.',             interval '3 days'),
  ('Black umbrella',               'umbrellas',   'g-eng',  array['black','long'],             'Long umbrella found beside the lockers.',                       interval '1 day 3 hours'),
  ('Blue Hydro Flask tumbler',     'bottles',     'g-gym',  array['blue','steel','32oz'],      'Insulated tumbler found at the bleachers.',                     interval '5 days'),
  ('Black wallet',                 'wallets',     'g-main', array['black','leather'],          'Bifold wallet handed in by a student.',                         interval '2 days 5 hours'),
  ('iPhone 13',                    'electronics', 'g-lib',  array['midnight','cracked'],       'Phone found on a charging bench, screen locked.',               interval '6 hours'),
  ('Grey backpack',                'bags',        'g-eng',  array['grey','nike'],              'Backpack left in the engineering lobby.',                       interval '12 days'),
  ('Casio fx-991 calculator',      'stationery',  'g-lib',  array['scientific','black'],       'Scientific calculator found in a study room.',                  interval '35 days'),
  ('Black-framed eyeglasses',      'accessories', 'g-main', array['glasses','black frame'],    'Eyeglasses in a soft case.',                                    interval '41 days'),
  ('House keys with red lanyard',  'keys',        'g-gym',  array['red','lanyard'],            'Three keys on a red lanyard.',                                  interval '52 days'),
  ('Student ID card',              'ids',         'g-main', array['id','card'],                'Student ID card, name withheld for privacy.',                   interval '18 days'),
  ('AirPods case',                 'electronics', 'g-lib',  array['white','earbuds'],          'White earbuds charging case.',                                  interval '4 days'),
  ('Maroon hoodie',                'clothing',    'g-gym',  array['maroon','hoodie'],          'Pullover hoodie, size M.',                                      interval '8 days'),
  ('Sony wireless headphones',     'electronics', 'g-eng',  array['black','over-ear','sony'],  'Over-ear wireless headphones in a grey pouch.',                 interval '32 hours'),
  ('Silver wristwatch',            'accessories', 'g-gym',  array['silver','analog','watch'],  'Analog steel watch found near the locker benches.',             interval '6 days 4 hours'),
  ('USB-C laptop charger',         'electronics', 'g-lib',  array['white','usb-c','65w'],      'Braided USB-C power adapter left plugged under table 6.',       interval '50 hours'),
  ('Anker 10000mAh power bank',    'electronics', 'g-main', array['black','anker','battery'],  'Matte black portable charger with short cable.',                interval '9 days'),
  ('Stainless steel sports bottle','bottles',     'g-main', array['silver','metal','bottle'],  'Brushed steel water bottle with carabiner clip.',               interval '14 days'),
  ('Dotted engineering notebook',  'stationery',  'g-eng',  array['green','grid','notebook'],  'Hardcover A5 notebook left in lecture room 302.',               interval '7 days'),
  ('Brown cardholder purse',       'wallets',     'g-lib',  array['brown','leather','cards'],  'Slim leather card wallet found near the copier.',               interval '33 days')
) as v(title, category, gate, tags, descr, age);

with u as (select id from public.profiles order by id limit 1)
insert into public.reports (owner_id, title, category, gate, tags, description, lost_at, status)
select u.id, r.title, r.category, r.gate, r.tags, r.descr, now() - r.age, 'open'
from u, (values
  ('Black umbrella with wooden handle', 'umbrellas',   'g-lib',  array['black','payong'],         'Lost around the library reading hall after class.',    interval '3 days 3 hours'),
  ('MacBook 65W USB-C charger',         'electronics', 'g-lib',  array['white','usb-c','charger'],'Left plugged in beneath the quiet-zone outlets.',      interval '2 days 6 hours'),
  ('Silver analog wristwatch',          'accessories', 'g-gym',  array['silver','watch'],         'Took it off before basketball practice.',               interval '6 days 8 hours'),
  ('Calculus textbook and highlighter', 'stationery',  'g-eng',  array['calculus','book'],        'Thick paperback calculus book with yellow tabs.',       interval '29 hours'),
  ('Car key fob with brass keyring',    'keys',        'g-main', array['fob','brass','keys'],     'Dropped somewhere between the crosswalk and Main Gate.',interval '14 hours'),
  ('Navy denim jacket',                 'clothing',    'g-lib',  array['navy','denim','jacket'],  'Draped over a chair on the second floor.',              interval '4 days 2 hours')
) as r(title, category, gate, tags, descr, age);
