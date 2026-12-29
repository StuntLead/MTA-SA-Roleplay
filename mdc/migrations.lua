local migrations = {
    "alter table mdc_criminals modify details text default \"None.\";",
    -- where a 911 call came from, whether an officer took or closed it (see server/s_mdc_live.lua), and who
    "ALTER TABLE `mdc_calls` ADD `x` FLOAT NULL, ADD `y` FLOAT NULL, ADD `status` TINYINT NOT NULL DEFAULT 0, ADD `officer` INT NOT NULL DEFAULT 0;",
    -- the plates that the ANPR looks for. Some databases never had this table
    [[
        CREATE TABLE IF NOT EXISTS `mdc_anpr` (
            `id` INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            `vehicle_plate` VARCHAR(20) NOT NULL,
            `description` VARCHAR(255) NOT NULL DEFAULT '',
            `doneby` INT NOT NULL DEFAULT 0,
            `time` INT NOT NULL DEFAULT 0,
            `organization` VARCHAR(45) NOT NULL DEFAULT ''
        ) DEFAULT CHARSET=utf8;
    ]],
}
addEventHandler('onResourceStart', resourceRoot,
    function ()
        exports.mysql:createMigrations(getResourceName(getThisResource()), migrations)
    end
)
