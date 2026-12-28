-- The Descent now opens with a quest at level 4 (src/lib/game/face-door.ts).
-- Whoever could go down before keeps his way in: an open door for every hero
-- of level 4 and above. Data only; safe to run twice. A hero already on the
-- quest keeps his place in it.
INSERT INTO minigame_sessions (id, character_id, game_type, status, secret_data)
SELECT 'face_door:' || id, id, 'face_door', 'quest', '{"step":"open","freeDescent":false}'::jsonb
  FROM characters
 WHERE level >= 4
ON CONFLICT (id) DO NOTHING;
