SET @ENTRY := 210000;

DELETE FROM creature_template
WHERE entry = @ENTRY;

DELETE FROM creature_template_model
WHERE CreatureID = @ENTRY;

DELETE FROM creature
WHERE id = @ENTRY;
