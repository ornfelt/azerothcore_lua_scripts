-- For Custom_XP.lua, Hardcore.lua and Other_Menu.lua. Run this on the world database.
CREATE TABLE IF NOT EXISTS `custom_xp` (
  `CharID` int unsigned NOT NULL,
  `Rate` float unsigned NOT NULL DEFAULT '1',
  PRIMARY KEY (`CharID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
