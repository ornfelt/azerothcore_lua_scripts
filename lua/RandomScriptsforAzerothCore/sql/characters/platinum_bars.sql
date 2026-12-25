-- For Money_Conversion.lua. Run this on the characters database.
CREATE TABLE IF NOT EXISTS `Platinum_Bars` (
  `guid` int unsigned NOT NULL,
  `name` varchar(12) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `race` tinyint unsigned NOT NULL DEFAULT '0',
  `class` tinyint unsigned NOT NULL DEFAULT '0',
  `platinum_amount` int unsigned NOT NULL DEFAULT '0' COMMENT 'Gold bars',
  `platinum_pieces` int unsigned NOT NULL DEFAULT '0' COMMENT 'Gold coins',
  PRIMARY KEY (`guid`),
  KEY `idx_name` (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
