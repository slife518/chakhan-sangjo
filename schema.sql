-- 착한상조 DB. MySQL 관리자(root) 계정으로 한 번 실행합니다.
CREATE DATABASE IF NOT EXISTS chakhan_sangjo
  CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;

USE chakhan_sangjo;

CREATE TABLE IF NOT EXISTS estimate_requests (
  id         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  name       VARCHAR(50)  NOT NULL COMMENT '성함',
  phone      VARCHAR(11)  NOT NULL COMMENT '연락처 (숫자만)',
  region     VARCHAR(10)  NOT NULL COMMENT '장례 예상 지역',
  guests     VARCHAR(10)  NOT NULL COMMENT '조문객 수: 0, 50, 100, 200, unknown',
  urgency    TINYINT UNSIGNED NOT NULL COMMENT '0 미리 알아봄, 1 1주~한 달, 2 며칠 남지 않음, 3 임종',
  agreed_at  DATETIME NOT NULL COMMENT '개인정보 수집·이용 동의 시각',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_created_at (created_at)
) ENGINE=InnoDB;
