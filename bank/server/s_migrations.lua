local MIGRATIONS = {
	[[
		CREATE TABLE IF NOT EXISTS `bank_contacts` (
			`account` INT NOT NULL,
			`target` INT NOT NULL,
			PRIMARY KEY (`account`, `target`)
		) DEFAULT CHARSET=utf8;
	]],
	-- next_run is 0 while an order is stopped
	[[
		CREATE TABLE IF NOT EXISTS `bank_orders` (
			`id` INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			`account` INT NOT NULL,
			`target` INT NOT NULL,
			`amount` INT UNSIGNED NOT NULL,
			`reason` VARCHAR(100) NOT NULL DEFAULT '',
			`days` SMALLINT UNSIGNED NOT NULL,
			`next_run` INT UNSIGNED NOT NULL DEFAULT 0,
			`fails` TINYINT UNSIGNED NOT NULL DEFAULT 0,
			KEY `account` (`account`)
		) DEFAULT CHARSET=utf8;
	]],
	-- "account" gets the money when "payer" says yes
	[[
		CREATE TABLE IF NOT EXISTS `bank_requests` (
			`id` INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			`account` INT NOT NULL,
			`payer` INT NOT NULL,
			`amount` INT UNSIGNED NOT NULL,
			`reason` VARCHAR(100) NOT NULL DEFAULT '',
			`time` INT UNSIGNED NOT NULL,
			KEY `account` (`account`),
			KEY `payer` (`payer`)
		) DEFAULT CHARSET=utf8;
	]],
	-- Interest is for "base": the lowest amount since the last interest. day is the number of days since 1970.
	[[
		CREATE TABLE IF NOT EXISTS `bank_savings` (
			`id` INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			`account` INT NOT NULL,
			`name` VARCHAR(48) NOT NULL,
			`goal` INT UNSIGNED NOT NULL,
			`amount` INT UNSIGNED NOT NULL DEFAULT 0,
			`base` INT UNSIGNED NOT NULL DEFAULT 0,
			`earned` INT UNSIGNED NOT NULL DEFAULT 0,
			`last_interest` INT UNSIGNED NOT NULL DEFAULT 0,
			`day` INT UNSIGNED NOT NULL,
			KEY `account` (`account`)
		) DEFAULT CHARSET=utf8;
	]],
	-- What is inside is in the table items, with the type 7 and the ID of the box as its owner.
	[[
		CREATE TABLE IF NOT EXISTS `bank_boxes` (
			`id` INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			`account` INT NOT NULL,
			`size` TINYINT UNSIGNED NOT NULL,
			`paid_until` INT UNSIGNED NOT NULL,
			UNIQUE KEY `account` (`account`)
		) DEFAULT CHARSET=utf8 AUTO_INCREMENT=101;
	]],
	--[=[
		state: "promise" (waits until something is bought), "open", "bad" (not paid, and there is nothing to take),
		"paid", "taken" (the bank took the thing back)
	]=]
	[[
		CREATE TABLE IF NOT EXISTS `bank_loans` (
			`id` INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			`account` INT NOT NULL,
			`kind` VARCHAR(10) NOT NULL,
			`state` VARCHAR(10) NOT NULL,
			`amount` INT UNSIGNED NOT NULL,
			`weeks` TINYINT UNSIGNED NOT NULL,
			`rate` FLOAT NOT NULL,
			`payment` INT UNSIGNED NOT NULL DEFAULT 0,
			`remaining` INT UNSIGNED NOT NULL DEFAULT 0,
			`paid_weeks` TINYINT UNSIGNED NOT NULL DEFAULT 0,
			`late` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			`warnings` TINYINT UNSIGNED NOT NULL DEFAULT 0,
			`object` INT NOT NULL DEFAULT 0,
			`object_name` VARCHAR(100) NOT NULL DEFAULT '',
			`price` INT UNSIGNED NOT NULL DEFAULT 0,
			`next_run` INT UNSIGNED NOT NULL,
			KEY `account` (`account`),
			KEY `state` (`state`)
		) DEFAULT CHARSET=utf8;
	]],
	-- The stock exchange. prices has the price of every company as JSON, by their short names.
	[[
		CREATE TABLE IF NOT EXISTS `stock_history` (
			`time` INT UNSIGNED NOT NULL PRIMARY KEY,
			`prices` TEXT NOT NULL
		) DEFAULT CHARSET=utf8;
	]],
	[[
		CREATE TABLE IF NOT EXISTS `stock_news` (
			`id` INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			`time` INT UNSIGNED NOT NULL,
			`subject` VARCHAR(8) NOT NULL,
			`text` VARCHAR(160) NOT NULL,
			`change` FLOAT NOT NULL
		) DEFAULT CHARSET=utf8;
	]],
	-- What somebody has of a company. paid is what was put in, kept is how many shares get the next payout.
	[[
		CREATE TABLE IF NOT EXISTS `stock_shares` (
			`account` INT NOT NULL,
			`brand` VARCHAR(8) NOT NULL,
			`count` INT UNSIGNED NOT NULL DEFAULT 0,
			`paid` INT UNSIGNED NOT NULL DEFAULT 0,
			`kept` INT UNSIGNED NOT NULL DEFAULT 0,
			`next_payout` INT UNSIGNED NOT NULL DEFAULT 0,
			`bet_count` INT UNSIGNED NOT NULL DEFAULT 0,
			`bet_paid` INT UNSIGNED NOT NULL DEFAULT 0,
			PRIMARY KEY (`account`, `brand`)
		) DEFAULT CHARSET=utf8;
	]],
}

addEventHandler("onResourceStart", resourceRoot, function()
	exports.mysql:createMigrations(getResourceName(resource), MIGRATIONS)
end)
