function onUpdateDatabase()
	logger.info("Updating database to version 70 (add idle_hunts table with 'ready' status for offline hunting system)")

	if
		not db.query([[
		CREATE TABLE IF NOT EXISTS `idle_hunts` (
			`id` int(11) UNSIGNED NOT NULL AUTO_INCREMENT,
			`player_id` int(11) NOT NULL,
			`account_id` int(11) UNSIGNED NOT NULL,
			`world_id` int(3) UNSIGNED NOT NULL DEFAULT 1,
			`monster_key` varchar(48) NOT NULL,
			`monster_name` varchar(80) NOT NULL,
			`hours` tinyint(3) UNSIGNED NOT NULL DEFAULT 1,
			`started_at` bigint(20) UNSIGNED NOT NULL,
			`ends_at` bigint(20) UNSIGNED NOT NULL,
			`kills_estimated` int(11) UNSIGNED NOT NULL DEFAULT 0,
			`reward_exp` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
			`gold_paid` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
			`status` enum('running','completed','ready','claimed','cancelled') NOT NULL DEFAULT 'running',
			`claimed_exp` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
			`claimed_at` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
			PRIMARY KEY (`id`),
			INDEX `idx_idle_player_status` (`player_id`, `status`),
			INDEX `idx_idle_world_status` (`world_id`, `status`),
			INDEX `idx_idle_account` (`account_id`),
			CONSTRAINT `idle_hunts_players_fk`
				FOREIGN KEY (`player_id`) REFERENCES `players` (`id`)
				ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
	]])
	then
		error("Could not create idle_hunts")
	end

	if
		not db.query([[
		ALTER TABLE `idle_hunts`
		MODIFY COLUMN `status` enum('running','completed','ready','claimed','cancelled') NOT NULL DEFAULT 'running';
	]])
	then
		error("Could not ensure idle_hunts status enum")
	end
end
