-- Esquema PostgreSQL — Servicio Americano SPA

CREATE TABLE IF NOT EXISTS users (
    id SERIAL PRIMARY KEY,
    full_name TEXT NOT NULL,
    email VARCHAR(255),
    phone_number VARCHAR(16) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS technicians (
    id SERIAL PRIMARY KEY,
    full_name TEXT NOT NULL,
    email VARCHAR(255),
    phone_number VARCHAR(16) NOT NULL UNIQUE,  -- 16 dígitos normalizados (sin "+56 9")
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS services (
    id SERIAL PRIMARY KEY,
    user_id INT NOT NULL,
    commune TEXT NOT NULL,
    full_address TEXT NOT NULL,
    broken_device TEXT NOT NULL,
    device_brand TEXT NOT NULL,
    user_problem_description TEXT NOT NULL,

    scheduled_date TIMESTAMPTZ NOT NULL,
    google_event_id TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    technician_id INT NULL,

    FOREIGN KEY (user_id) REFERENCES users(id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,

    FOREIGN KEY (technician_id) REFERENCES technicians(id)
        ON DELETE SET NULL
        ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_services_scheduled_date ON services (scheduled_date);

CREATE INDEX IF NOT EXISTS idx_services_created_at
ON services (created_at);

CREATE INDEX IF NOT EXISTS idx_services_tech_scheduled
ON services (technician_id, scheduled_date);

-- Cola de avisos de citas nuevas. El trigger de abajo agrega una fila por cada
-- servicio insertado (desde la web o desde n8n), y el flujo "Notificar citas
-- agendadas" de n8n envía las pendientes y las marca con sent_at.
CREATE TABLE IF NOT EXISTS service_notifications (
    id SERIAL PRIMARY KEY,
    service_id INT NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    sent_at TIMESTAMPTZ,  -- NULL = pendiente de enviar

    -- Si la cita se cancela (se elimina) antes del aviso, el aviso se va con ella.
    FOREIGN KEY (service_id) REFERENCES services(id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_service_notifications_pending
ON service_notifications (id) WHERE sent_at IS NULL;

CREATE OR REPLACE FUNCTION enqueue_service_notification() RETURNS trigger AS $$
BEGIN
    INSERT INTO service_notifications (service_id) VALUES (NEW.id);
    RETURN NULL;  -- en un trigger AFTER el valor de retorno se ignora
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_services_enqueue_notification ON services;
CREATE TRIGGER trg_services_enqueue_notification
AFTER INSERT ON services
FOR EACH ROW EXECUTE FUNCTION enqueue_service_notification();