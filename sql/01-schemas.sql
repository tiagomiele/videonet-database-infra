-- Um schema e um usuário por serviço. Cada usuário é dono do seu schema e não
-- enxerga os demais. As tabelas são criadas pelo Flyway de cada serviço.

REVOKE ALL ON DATABASE :"banco" FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;

CREATE ROLE videonet_auth LOGIN PASSWORD :'auth_senha';
CREATE ROLE videonet_video LOGIN PASSWORD :'video_senha';
CREATE ROLE videonet_processor LOGIN PASSWORD :'processor_senha';

GRANT CONNECT ON DATABASE :"banco" TO videonet_auth, videonet_video, videonet_processor;

CREATE SCHEMA auth AUTHORIZATION videonet_auth;
CREATE SCHEMA video AUTHORIZATION videonet_video;
CREATE SCHEMA processor AUTHORIZATION videonet_processor;

ALTER ROLE videonet_auth SET search_path = auth;
ALTER ROLE videonet_video SET search_path = video;
ALTER ROLE videonet_processor SET search_path = processor;
