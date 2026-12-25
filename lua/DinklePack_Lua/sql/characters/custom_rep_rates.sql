-- For CustomContent/HardcoreMode/Hardcore.lua. Run this on the characters database.
CREATE TABLE IF NOT EXISTS `custom_rep_rates` (
  `CharID` int unsigned NOT NULL,
  `RepRate` int NOT NULL DEFAULT '1',
  PRIMARY KEY (`CharID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
