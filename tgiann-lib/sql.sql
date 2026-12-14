CREATE TABLE IF NOT EXISTS `tgiann_lib_lang` (
  `identifier` varchar(255) DEFAULT NULL,
  `lang` varchar(50) DEFAULT NULL,
  UNIQUE KEY `identifier` (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_general_ci;

CREATE TABLE IF NOT EXISTS `tgiann_lib_player_ownable` (
  `keyName` varchar(255) DEFAULT NULL,
  `owner` varchar(255) DEFAULT NULL,
  `money` bigint(20) DEFAULT NULL,
  `rentTime` int(11) DEFAULT NULL,
  `rentMultiplier` float DEFAULT 1,
  `id` int(11) NOT NULL AUTO_INCREMENT,
  PRIMARY KEY (`id`),
  UNIQUE KEY `keyName` (`keyName`)
) ENGINE=InnoDB AUTO_INCREMENT=7 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `tgiann_lib_player_ownable_purchases` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `citizenId` varchar(255) DEFAULT NULL,
  `keyName` varchar(255) DEFAULT NULL,
  `price` bigint(20) DEFAULT 0,
  `priceType` varchar(50) DEFAULT 'bank',
  `purchasedAt` int(11) DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `tgiann_lib_player_ownable_employee` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `keyName` varchar(50) DEFAULT NULL,
  `citizenId` varchar(255) DEFAULT NULL,
  `name` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `keyName_citizenId` (`keyName`, `citizenId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
