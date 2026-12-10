CREATE TABLE IF NOT EXISTS lm_lots (
 id CHAR(36) CHARACTER SET ascii PRIMARY KEY, seller VARCHAR(64) NOT NULL, seller_name VARCHAR(128) NOT NULL,
 item VARCHAR(100) NOT NULL, label VARCHAR(128) NOT NULL, category VARCHAR(100) NOT NULL, quantity INT UNSIGNED NOT NULL,
 metadata LONGTEXT NOT NULL, kind ENUM('fixed','auction') NOT NULL, price BIGINT UNSIGNED NOT NULL,
 fee_bps INT UNSIGNED NOT NULL, min_step BIGINT UNSIGNED NOT NULL, extend_window INT UNSIGNED NOT NULL, max_extension INT UNSIGNED NOT NULL,
 max_bid BIGINT UNSIGNED NOT NULL, created_at BIGINT UNSIGNED NOT NULL, original_end BIGINT UNSIGNED NOT NULL, ends_at BIGINT UNSIGNED NOT NULL,
 status ENUM('publishing','active','sold','expired','cancelled','admin_cancelled','failed') NOT NULL,
 leader VARCHAR(64) NULL, leader_name VARCHAR(128) NULL, bid_amount BIGINT UNSIGNED NOT NULL DEFAULT 0,
 buyer VARCHAR(64) NULL, closed_at BIGINT UNSIGNED NULL, reason VARCHAR(255) NULL, version INT UNSIGNED NOT NULL DEFAULT 0,
 KEY idx_market(status,kind,ends_at,id), KEY idx_price(status,price,id), KEY idx_category(status,category,id),
 KEY idx_seller(seller,status,created_at), KEY idx_buyer(buyer,closed_at), KEY idx_leader(leader,status), KEY idx_created(status,created_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS lm_claims (
 id CHAR(36) CHARACTER SET ascii PRIMARY KEY, origin VARCHAR(100) CHARACTER SET ascii NOT NULL UNIQUE,
 lot_id CHAR(36) CHARACTER SET ascii NOT NULL, owner VARCHAR(64) NOT NULL,
 kind ENUM('item','money') NOT NULL, reason VARCHAR(32) NOT NULL, amount BIGINT UNSIGNED NOT NULL,
 status ENUM('available','claimed') NOT NULL DEFAULT 'available', created_at BIGINT UNSIGNED NOT NULL, claimed_at BIGINT UNSIGNED NULL,
 KEY idx_owner(owner,status,created_at), KEY idx_lot(lot_id), FOREIGN KEY(lot_id) REFERENCES lm_lots(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS lm_ops (
 id CHAR(36) CHARACTER SET ascii PRIMARY KEY, actor VARCHAR(64) NOT NULL, request_id VARCHAR(80) CHARACTER SET ascii NOT NULL,
 lot_id CHAR(36) CHARACTER SET ascii NOT NULL, claim_id CHAR(36) CHARACTER SET ascii NULL,
 action VARCHAR(24) NOT NULL, state ENUM('intent','applied','done','failed','review') NOT NULL,
 amount BIGINT UNSIGNED NOT NULL, payload LONGTEXT NOT NULL, result VARCHAR(255) NULL,
 created_at BIGINT UNSIGNED NOT NULL, updated_at BIGINT UNSIGNED NOT NULL,
 UNIQUE KEY idx_request(actor,request_id), KEY idx_recovery(state,created_at), KEY idx_lot(lot_id,created_at),
 FOREIGN KEY(lot_id) REFERENCES lm_lots(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS lm_locks (
 scope VARCHAR(80) CHARACTER SET ascii PRIMARY KEY, target CHAR(36) CHARACTER SET ascii NOT NULL,
 op_id CHAR(36) CHARACTER SET ascii NOT NULL, UNIQUE KEY idx_op(op_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS lm_bids (
 id CHAR(36) CHARACTER SET ascii PRIMARY KEY, lot_id CHAR(36) CHARACTER SET ascii NOT NULL,
 bidder VARCHAR(64) NOT NULL, bidder_name VARCHAR(128) NOT NULL, amount BIGINT UNSIGNED NOT NULL, created_at BIGINT UNSIGNED NOT NULL,
 KEY idx_lot(lot_id,created_at,id), KEY idx_bidder(bidder,created_at,lot_id), FOREIGN KEY(lot_id) REFERENCES lm_lots(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS lm_journal (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY, op_id CHAR(36) CHARACTER SET ascii NOT NULL, lot_id CHAR(36) CHARACTER SET ascii NOT NULL,
 actor VARCHAR(64) NOT NULL, event VARCHAR(40) NOT NULL, amount BIGINT UNSIGNED NOT NULL, detail VARCHAR(255) NOT NULL, created_at BIGINT UNSIGNED NOT NULL,
 KEY idx_lot(lot_id,id), KEY idx_op(op_id,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
