-- ============================================================================
-- Asistente Empresarial VADEXA - Base de datos financiera para Supabase
-- ============================================================================
-- Motor: PostgreSQL (Supabase)
-- Esquema: public
--
-- Contenido:
--   1. Tablas financieras: facturas, gastos y cuentas por cobrar.
--   2. Índices de apoyo para las búsquedas del agente.
--   3. Datos de demostración de cuatro años (2023-2026).
--   4. Seguridad a nivel de fila (RLS) de solo lectura, opcional.
--
-- Cómo usarlo:
--   1. Abre tu proyecto en Supabase.
--   2. Ve a "SQL Editor" -> "New query".
--   3. Pega el archivo completo y pulsa "Run".
--
-- Los datos son ficticios y sirven únicamente para demostración.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Tablas
-- ----------------------------------------------------------------------------
create table if not exists public.invoices (
    invoice_id  text primary key,
    customer    text not null,
    issue_date  date not null,
    due_date    date not null,
    subtotal    numeric(12, 2) not null,
    tax         numeric(12, 2) not null,
    total       numeric(12, 2) not null,
    currency    text not null default 'PEN',
    status      text not null
);

create table if not exists public.expenses (
    expense_id      text primary key,
    category        text not null,
    description     text not null,
    amount          numeric(12, 2) not null,
    expense_date    date not null,
    payment_method  text not null,
    vehicle_plate   text
);

create table if not exists public.receivables (
    receivable_id  text primary key,
    customer       text not null,
    invoice_id     text not null references public.invoices(invoice_id),
    amount         numeric(12, 2) not null,
    paid_amount    numeric(12, 2) not null default 0,
    balance        numeric(12, 2) not null,
    due_date       date not null,
    status         text not null
);

-- ----------------------------------------------------------------------------
-- 2. Índices
-- ----------------------------------------------------------------------------
create index if not exists idx_invoices_customer
    on public.invoices (customer, issue_date desc);
create index if not exists idx_expenses_date
    on public.expenses (expense_date desc);
create index if not exists idx_receivables_customer
    on public.receivables (customer, due_date);

-- ----------------------------------------------------------------------------
-- 3. Datos de demostración (2023-2026)
-- ----------------------------------------------------------------------------
-- Si quieres vaciar las tablas antes de recargar la información, descomenta:
-- truncate table public.receivables, public.expenses, public.invoices;

insert into public.invoices (invoice_id, customer, issue_date, due_date, subtotal, tax, total, currency, status) values
    ('FT-2023-01', 'Comercial Andina', '2023-01-05', '2023-02-04', 15200.00, 2736.00, 17936.00, 'PEN', 'Vencida'),
    ('FT-2023-02', 'Alimentos del Norte', '2023-02-05', '2023-03-07', 10700.00, 1926.00, 12626.00, 'PEN', 'Pagada'),
    ('FT-2023-03', 'Minerales del Sur', '2023-03-05', '2023-04-04', 20300.00, 3654.00, 23954.00, 'PEN', 'Anulada'),
    ('FT-2023-04', 'Textiles Lima', '2023-04-05', '2023-05-05', 14200.00, 2556.00, 16756.00, 'PEN', 'Pagada'),
    ('FT-2023-05', 'Agroexport Perú', '2023-05-05', '2023-06-04', 10500.00, 1890.00, 12390.00, 'PEN', 'Pagada'),
    ('FT-2023-06', 'Distribuciones Sol', '2023-06-05', '2023-07-05', 24000.00, 4320.00, 28320.00, 'PEN', 'Pagada'),
    ('FT-2023-07', 'Farmacéutica Vida', '2023-07-05', '2023-08-04', 16100.00, 2898.00, 18998.00, 'PEN', 'Anulada'),
    ('FT-2023-08', 'Construcciones Valle', '2023-08-05', '2023-09-04', 10600.00, 1908.00, 12508.00, 'PEN', 'Pagada'),
    ('FT-2023-09', 'Comercial Andina', '2023-09-05', '2023-10-05', 13900.00, 2502.00, 16402.00, 'PEN', 'Pagada'),
    ('FT-2023-10', 'Alimentos del Norte', '2023-10-05', '2023-11-04', 23900.00, 4302.00, 28202.00, 'PEN', 'Pagada'),
    ('FT-2023-11', 'Minerales del Sur', '2023-11-05', '2023-12-05', 8100.00, 1458.00, 9558.00, 'PEN', 'Pagada'),
    ('FT-2023-12', 'Textiles Lima', '2023-12-05', '2024-01-04', 14000.00, 2520.00, 16520.00, 'PEN', 'Pagada'),
    ('FT-2024-01', 'Alimentos del Norte', '2024-01-05', '2024-02-04', 14000.00, 2520.00, 16520.00, 'PEN', 'Pagada'),
    ('FT-2024-02', 'Minerales del Sur', '2024-02-05', '2024-03-06', 9700.00, 1746.00, 11446.00, 'PEN', 'Pagada'),
    ('FT-2024-03', 'Textiles Lima', '2024-03-05', '2024-04-04', 18000.00, 3240.00, 21240.00, 'PEN', 'Pagada'),
    ('FT-2024-04', 'Agroexport Perú', '2024-04-05', '2024-05-05', 19700.00, 3546.00, 23246.00, 'PEN', 'Vencida'),
    ('FT-2024-05', 'Distribuciones Sol', '2024-05-05', '2024-06-04', 23300.00, 4194.00, 27494.00, 'PEN', 'Pagada'),
    ('FT-2024-06', 'Farmacéutica Vida', '2024-06-05', '2024-07-05', 24400.00, 4392.00, 28792.00, 'PEN', 'Anulada'),
    ('FT-2024-07', 'Construcciones Valle', '2024-07-05', '2024-08-04', 10800.00, 1944.00, 12744.00, 'PEN', 'Vencida'),
    ('FT-2024-08', 'Comercial Andina', '2024-08-05', '2024-09-04', 19700.00, 3546.00, 23246.00, 'PEN', 'Vencida'),
    ('FT-2024-09', 'Alimentos del Norte', '2024-09-05', '2024-10-05', 7300.00, 1314.00, 8614.00, 'PEN', 'Pagada'),
    ('FT-2024-10', 'Minerales del Sur', '2024-10-05', '2024-11-04', 15900.00, 2862.00, 18762.00, 'PEN', 'Pagada'),
    ('FT-2024-11', 'Textiles Lima', '2024-11-05', '2024-12-05', 18600.00, 3348.00, 21948.00, 'PEN', 'Anulada'),
    ('FT-2024-12', 'Agroexport Perú', '2024-12-05', '2025-01-04', 22000.00, 3960.00, 25960.00, 'PEN', 'Vencida'),
    ('FT-2025-01', 'Minerales del Sur', '2025-01-05', '2025-02-04', 14600.00, 2628.00, 17228.00, 'PEN', 'Pagada'),
    ('FT-2025-02', 'Textiles Lima', '2025-02-05', '2025-03-07', 18300.00, 3294.00, 21594.00, 'PEN', 'Vencida'),
    ('FT-2025-03', 'Agroexport Perú', '2025-03-05', '2025-04-04', 8700.00, 1566.00, 10266.00, 'PEN', 'Pagada'),
    ('FT-2025-04', 'Distribuciones Sol', '2025-04-05', '2025-05-05', 8000.00, 1440.00, 9440.00, 'PEN', 'Anulada'),
    ('FT-2025-05', 'Farmacéutica Vida', '2025-05-05', '2025-06-04', 6100.00, 1098.00, 7198.00, 'PEN', 'Anulada'),
    ('FT-2025-06', 'Construcciones Valle', '2025-06-05', '2025-07-05', 11400.00, 2052.00, 13452.00, 'PEN', 'Vencida'),
    ('FT-2025-07', 'Comercial Andina', '2025-07-05', '2025-08-04', 10100.00, 1818.00, 11918.00, 'PEN', 'Vencida'),
    ('FT-2025-08', 'Alimentos del Norte', '2025-08-05', '2025-09-04', 15800.00, 2844.00, 18644.00, 'PEN', 'Pagada'),
    ('FT-2025-09', 'Minerales del Sur', '2025-09-05', '2025-10-05', 9000.00, 1620.00, 10620.00, 'PEN', 'Pagada'),
    ('FT-2025-10', 'Textiles Lima', '2025-10-05', '2025-11-04', 8800.00, 1584.00, 10384.00, 'PEN', 'Pagada'),
    ('FT-2025-11', 'Agroexport Perú', '2025-11-05', '2025-12-05', 8400.00, 1512.00, 9912.00, 'PEN', 'Pagada'),
    ('FT-2025-12', 'Distribuciones Sol', '2025-12-05', '2026-01-04', 15900.00, 2862.00, 18762.00, 'PEN', 'Pagada'),
    ('FT-2026-01', 'Textiles Lima', '2026-01-05', '2026-02-04', 13800.00, 2484.00, 16284.00, 'PEN', 'Anulada'),
    ('FT-2026-02', 'Agroexport Perú', '2026-02-05', '2026-03-07', 10700.00, 1926.00, 12626.00, 'PEN', 'Vencida'),
    ('FT-2026-03', 'Distribuciones Sol', '2026-03-05', '2026-04-04', 9700.00, 1746.00, 11446.00, 'PEN', 'Pagada'),
    ('FT-2026-04', 'Farmacéutica Vida', '2026-04-05', '2026-05-05', 15900.00, 2862.00, 18762.00, 'PEN', 'Pagada'),
    ('FT-2026-05', 'Construcciones Valle', '2026-05-05', '2026-06-04', 9700.00, 1746.00, 11446.00, 'PEN', 'Pagada'),
    ('FT-2026-06', 'Comercial Andina', '2026-06-05', '2026-07-05', 10100.00, 1818.00, 11918.00, 'PEN', 'Pagada'),
    ('FT-2026-07', 'Alimentos del Norte', '2026-07-05', '2026-08-04', 18900.00, 3402.00, 22302.00, 'PEN', 'Pagada'),
    ('FT-2026-08', 'Minerales del Sur', '2026-08-05', '2026-09-04', 25800.00, 4644.00, 30444.00, 'PEN', 'Pagada'),
    ('FT-2026-09', 'Textiles Lima', '2026-09-05', '2026-10-05', 23900.00, 4302.00, 28202.00, 'PEN', 'Vencida'),
    ('FT-2026-10', 'Agroexport Perú', '2026-10-05', '2026-11-04', 14600.00, 2628.00, 17228.00, 'PEN', 'Pagada'),
    ('FT-2026-11', 'Distribuciones Sol', '2026-11-05', '2026-12-05', 15500.00, 2790.00, 18290.00, 'PEN', 'Pendiente')
on conflict (invoice_id) do nothing;

insert into public.expenses (expense_id, category, description, amount, expense_date, payment_method, vehicle_plate) values
    ('GS-2023-001', 'Combustible', 'Diesel para la ruta Lima-Arequipa', 5750.00, '2023-01-14', 'Transferencia', 'VXA-106'),
    ('GS-2023-002', 'Mantenimiento', 'Mantenimiento preventivo de VXA-105', 3230.00, '2023-01-04', 'Transferencia', 'VXA-105'),
    ('GS-2023-003', 'Peajes', 'Peajes de la ruta Lima-Arequipa', 1660.00, '2023-02-09', 'Efectivo', 'VXA-106'),
    ('GS-2023-004', 'Planilla', 'Planilla operativa del periodo 2023-02', 27450.00, '2023-02-14', 'Transferencia', null),
    ('GS-2023-005', 'Seguros', 'Póliza de la flota del periodo 2023-03', 4840.00, '2023-03-06', 'Transferencia', null),
    ('GS-2023-006', 'Administrativo', 'Servicios administrativos del periodo 2023-03', 1520.00, '2023-03-23', 'Tarjeta', null),
    ('GS-2023-007', 'Combustible', 'Diesel para la ruta Arequipa-Lima', 5200.00, '2023-04-05', 'Transferencia', 'VXA-103'),
    ('GS-2023-008', 'Mantenimiento', 'Mantenimiento preventivo de VXA-106', 1800.00, '2023-04-22', 'Transferencia', 'VXA-106'),
    ('GS-2023-009', 'Peajes', 'Peajes de la ruta Lima-Arequipa', 820.00, '2023-05-15', 'Efectivo', 'VXA-102'),
    ('GS-2023-010', 'Planilla', 'Planilla operativa del periodo 2023-05', 28960.00, '2023-05-15', 'Transferencia', null),
    ('GS-2023-011', 'Seguros', 'Póliza de la flota del periodo 2023-06', 5300.00, '2023-06-10', 'Transferencia', null),
    ('GS-2023-012', 'Administrativo', 'Servicios administrativos del periodo 2023-06', 2180.00, '2023-06-20', 'Tarjeta', null),
    ('GS-2023-013', 'Combustible', 'Diesel para la ruta Lima-Piura', 7190.00, '2023-07-27', 'Transferencia', 'VXA-107'),
    ('GS-2023-014', 'Mantenimiento', 'Mantenimiento preventivo de VXA-102', 1070.00, '2023-07-09', 'Transferencia', 'VXA-102'),
    ('GS-2023-015', 'Peajes', 'Peajes de la ruta Lima-Arequipa', 710.00, '2023-08-14', 'Efectivo', 'VXA-107'),
    ('GS-2023-016', 'Planilla', 'Planilla operativa del periodo 2023-08', 26350.00, '2023-08-03', 'Transferencia', null),
    ('GS-2023-017', 'Seguros', 'Póliza de la flota del periodo 2023-09', 5510.00, '2023-09-22', 'Transferencia', null),
    ('GS-2023-018', 'Administrativo', 'Servicios administrativos del periodo 2023-09', 1760.00, '2023-09-20', 'Tarjeta', null),
    ('GS-2023-019', 'Combustible', 'Diesel para la ruta Lima-Cusco', 6830.00, '2023-10-24', 'Transferencia', 'VXA-101'),
    ('GS-2023-020', 'Mantenimiento', 'Mantenimiento preventivo de VXA-102', 3290.00, '2023-10-27', 'Transferencia', 'VXA-102'),
    ('GS-2023-021', 'Peajes', 'Peajes de la ruta Arequipa-Lima', 860.00, '2023-11-20', 'Efectivo', 'VXA-105'),
    ('GS-2023-022', 'Planilla', 'Planilla operativa del periodo 2023-11', 27740.00, '2023-11-22', 'Transferencia', null),
    ('GS-2023-023', 'Seguros', 'Póliza de la flota del periodo 2023-12', 5100.00, '2023-12-26', 'Transferencia', null),
    ('GS-2023-024', 'Administrativo', 'Servicios administrativos del periodo 2023-12', 1270.00, '2023-12-20', 'Tarjeta', null),
    ('GS-2024-001', 'Combustible', 'Diesel para la ruta Lima-Piura', 6990.00, '2024-01-04', 'Transferencia', 'VXA-101'),
    ('GS-2024-002', 'Mantenimiento', 'Mantenimiento preventivo de VXA-106', 3020.00, '2024-01-18', 'Transferencia', 'VXA-106'),
    ('GS-2024-003', 'Peajes', 'Peajes de la ruta Lima-Piura', 1600.00, '2024-02-04', 'Efectivo', 'VXA-105'),
    ('GS-2024-004', 'Planilla', 'Planilla operativa del periodo 2024-02', 26910.00, '2024-02-22', 'Transferencia', null),
    ('GS-2024-005', 'Seguros', 'Póliza de la flota del periodo 2024-03', 5130.00, '2024-03-07', 'Transferencia', null),
    ('GS-2024-006', 'Administrativo', 'Servicios administrativos del periodo 2024-03', 1650.00, '2024-03-27', 'Tarjeta', null),
    ('GS-2024-007', 'Combustible', 'Diesel para la ruta Lima-Arequipa', 6950.00, '2024-04-07', 'Transferencia', 'VXA-107'),
    ('GS-2024-008', 'Mantenimiento', 'Mantenimiento preventivo de VXA-105', 2080.00, '2024-04-03', 'Transferencia', 'VXA-105'),
    ('GS-2024-009', 'Peajes', 'Peajes de la ruta Lima-Cusco', 1020.00, '2024-05-14', 'Efectivo', 'VXA-103'),
    ('GS-2024-010', 'Planilla', 'Planilla operativa del periodo 2024-05', 28160.00, '2024-05-25', 'Transferencia', null),
    ('GS-2024-011', 'Seguros', 'Póliza de la flota del periodo 2024-06', 5080.00, '2024-06-24', 'Transferencia', null),
    ('GS-2024-012', 'Administrativo', 'Servicios administrativos del periodo 2024-06', 1760.00, '2024-06-20', 'Tarjeta', null),
    ('GS-2024-013', 'Combustible', 'Diesel para la ruta Arequipa-Lima', 4990.00, '2024-07-17', 'Transferencia', 'VXA-101'),
    ('GS-2024-014', 'Mantenimiento', 'Mantenimiento preventivo de VXA-102', 3410.00, '2024-07-05', 'Transferencia', 'VXA-102'),
    ('GS-2024-015', 'Peajes', 'Peajes de la ruta Lima-Cusco', 670.00, '2024-08-24', 'Efectivo', 'VXA-101'),
    ('GS-2024-016', 'Planilla', 'Planilla operativa del periodo 2024-08', 28950.00, '2024-08-19', 'Transferencia', null),
    ('GS-2024-017', 'Seguros', 'Póliza de la flota del periodo 2024-09', 5210.00, '2024-09-22', 'Transferencia', null),
    ('GS-2024-018', 'Administrativo', 'Servicios administrativos del periodo 2024-09', 1900.00, '2024-09-17', 'Tarjeta', null),
    ('GS-2024-019', 'Combustible', 'Diesel para la ruta Lima-Piura', 5310.00, '2024-10-10', 'Transferencia', 'VXA-102'),
    ('GS-2024-020', 'Mantenimiento', 'Mantenimiento preventivo de VXA-105', 2070.00, '2024-10-17', 'Transferencia', 'VXA-105'),
    ('GS-2024-021', 'Peajes', 'Peajes de la ruta Lima-Cusco', 960.00, '2024-11-22', 'Efectivo', 'VXA-103'),
    ('GS-2024-022', 'Planilla', 'Planilla operativa del periodo 2024-11', 29000.00, '2024-11-09', 'Transferencia', null),
    ('GS-2024-023', 'Seguros', 'Póliza de la flota del periodo 2024-12', 5300.00, '2024-12-25', 'Transferencia', null),
    ('GS-2024-024', 'Administrativo', 'Servicios administrativos del periodo 2024-12', 1230.00, '2024-12-21', 'Tarjeta', null),
    ('GS-2025-001', 'Combustible', 'Diesel para la ruta Arequipa-Lima', 6160.00, '2025-01-12', 'Transferencia', 'VXA-103'),
    ('GS-2025-002', 'Mantenimiento', 'Mantenimiento preventivo de VXA-104', 3360.00, '2025-01-08', 'Transferencia', 'VXA-104'),
    ('GS-2025-003', 'Peajes', 'Peajes de la ruta Trujillo-Chiclayo', 730.00, '2025-02-16', 'Efectivo', 'VXA-106'),
    ('GS-2025-004', 'Planilla', 'Planilla operativa del periodo 2025-02', 26690.00, '2025-02-20', 'Transferencia', null),
    ('GS-2025-005', 'Seguros', 'Póliza de la flota del periodo 2025-03', 5450.00, '2025-03-19', 'Transferencia', null),
    ('GS-2025-006', 'Administrativo', 'Servicios administrativos del periodo 2025-03', 2240.00, '2025-03-20', 'Tarjeta', null),
    ('GS-2025-007', 'Combustible', 'Diesel para la ruta Trujillo-Chiclayo', 6100.00, '2025-04-24', 'Transferencia', 'VXA-102'),
    ('GS-2025-008', 'Mantenimiento', 'Mantenimiento preventivo de VXA-107', 1130.00, '2025-04-14', 'Transferencia', 'VXA-107'),
    ('GS-2025-009', 'Peajes', 'Peajes de la ruta Lima-Cusco', 1610.00, '2025-05-06', 'Efectivo', 'VXA-103'),
    ('GS-2025-010', 'Planilla', 'Planilla operativa del periodo 2025-05', 26550.00, '2025-05-07', 'Transferencia', null),
    ('GS-2025-011', 'Seguros', 'Póliza de la flota del periodo 2025-06', 5030.00, '2025-06-22', 'Transferencia', null),
    ('GS-2025-012', 'Administrativo', 'Servicios administrativos del periodo 2025-06', 2460.00, '2025-06-22', 'Tarjeta', null),
    ('GS-2025-013', 'Combustible', 'Diesel para la ruta Arequipa-Lima', 5940.00, '2025-07-21', 'Transferencia', 'VXA-107'),
    ('GS-2025-014', 'Mantenimiento', 'Mantenimiento preventivo de VXA-103', 3160.00, '2025-07-14', 'Transferencia', 'VXA-103'),
    ('GS-2025-015', 'Peajes', 'Peajes de la ruta Lima-Arequipa', 1790.00, '2025-08-03', 'Efectivo', 'VXA-102'),
    ('GS-2025-016', 'Planilla', 'Planilla operativa del periodo 2025-08', 27350.00, '2025-08-18', 'Transferencia', null),
    ('GS-2025-017', 'Seguros', 'Póliza de la flota del periodo 2025-09', 4810.00, '2025-09-08', 'Transferencia', null),
    ('GS-2025-018', 'Administrativo', 'Servicios administrativos del periodo 2025-09', 1590.00, '2025-09-24', 'Tarjeta', null),
    ('GS-2025-019', 'Combustible', 'Diesel para la ruta Arequipa-Lima', 5060.00, '2025-10-13', 'Transferencia', 'VXA-104'),
    ('GS-2025-020', 'Mantenimiento', 'Mantenimiento preventivo de VXA-107', 1050.00, '2025-10-13', 'Transferencia', 'VXA-107'),
    ('GS-2025-021', 'Peajes', 'Peajes de la ruta Lima-Cusco', 1720.00, '2025-11-07', 'Efectivo', 'VXA-101'),
    ('GS-2025-022', 'Planilla', 'Planilla operativa del periodo 2025-11', 27870.00, '2025-11-10', 'Transferencia', null),
    ('GS-2025-023', 'Seguros', 'Póliza de la flota del periodo 2025-12', 5200.00, '2025-12-16', 'Transferencia', null),
    ('GS-2025-024', 'Administrativo', 'Servicios administrativos del periodo 2025-12', 2360.00, '2025-12-03', 'Tarjeta', null),
    ('GS-2026-001', 'Combustible', 'Diesel para la ruta Lima-Cusco', 6990.00, '2026-01-11', 'Transferencia', 'VXA-107'),
    ('GS-2026-002', 'Mantenimiento', 'Mantenimiento preventivo de VXA-103', 3090.00, '2026-01-14', 'Transferencia', 'VXA-103'),
    ('GS-2026-003', 'Peajes', 'Peajes de la ruta Lima-Arequipa', 1350.00, '2026-02-25', 'Efectivo', 'VXA-102'),
    ('GS-2026-004', 'Planilla', 'Planilla operativa del periodo 2026-02', 27240.00, '2026-02-09', 'Transferencia', null),
    ('GS-2026-005', 'Seguros', 'Póliza de la flota del periodo 2026-03', 5510.00, '2026-03-11', 'Transferencia', null),
    ('GS-2026-006', 'Administrativo', 'Servicios administrativos del periodo 2026-03', 2590.00, '2026-03-06', 'Tarjeta', null),
    ('GS-2026-007', 'Combustible', 'Diesel para la ruta Arequipa-Lima', 6210.00, '2026-04-17', 'Transferencia', 'VXA-105'),
    ('GS-2026-008', 'Mantenimiento', 'Mantenimiento preventivo de VXA-104', 3120.00, '2026-04-25', 'Transferencia', 'VXA-104'),
    ('GS-2026-009', 'Peajes', 'Peajes de la ruta Lima-Arequipa', 840.00, '2026-05-05', 'Efectivo', 'VXA-103'),
    ('GS-2026-010', 'Planilla', 'Planilla operativa del periodo 2026-05', 28500.00, '2026-05-15', 'Transferencia', null),
    ('GS-2026-011', 'Seguros', 'Póliza de la flota del periodo 2026-06', 5080.00, '2026-06-18', 'Transferencia', null),
    ('GS-2026-012', 'Administrativo', 'Servicios administrativos del periodo 2026-06', 2300.00, '2026-06-10', 'Tarjeta', null),
    ('GS-2026-013', 'Combustible', 'Diesel para la ruta Trujillo-Chiclayo', 6640.00, '2026-07-13', 'Transferencia', 'VXA-104'),
    ('GS-2026-014', 'Mantenimiento', 'Mantenimiento preventivo de VXA-106', 3420.00, '2026-07-07', 'Transferencia', 'VXA-106'),
    ('GS-2026-015', 'Peajes', 'Peajes de la ruta Lima-Cusco', 760.00, '2026-08-24', 'Efectivo', 'VXA-105'),
    ('GS-2026-016', 'Planilla', 'Planilla operativa del periodo 2026-08', 27670.00, '2026-08-10', 'Transferencia', null),
    ('GS-2026-017', 'Seguros', 'Póliza de la flota del periodo 2026-09', 5040.00, '2026-09-21', 'Transferencia', null),
    ('GS-2026-018', 'Administrativo', 'Servicios administrativos del periodo 2026-09', 1940.00, '2026-09-23', 'Tarjeta', null),
    ('GS-2026-019', 'Combustible', 'Diesel para la ruta Lima-Cusco', 6500.00, '2026-10-25', 'Transferencia', 'VXA-104'),
    ('GS-2026-020', 'Mantenimiento', 'Mantenimiento preventivo de VXA-103', 940.00, '2026-10-24', 'Transferencia', 'VXA-103'),
    ('GS-2026-021', 'Peajes', 'Peajes de la ruta Lima-Arequipa', 640.00, '2026-11-22', 'Efectivo', 'VXA-102'),
    ('GS-2026-022', 'Planilla', 'Planilla operativa del periodo 2026-11', 26280.00, '2026-11-16', 'Transferencia', null)
on conflict (expense_id) do nothing;

insert into public.receivables (receivable_id, customer, invoice_id, amount, paid_amount, balance, due_date, status) values
    ('CC-2023-01', 'Comercial Andina', 'FT-2023-01', 17936.00, 0.00, 17936.00, '2023-02-04', 'Vencida'),
    ('CC-2024-04', 'Agroexport Perú', 'FT-2024-04', 23246.00, 0.00, 23246.00, '2024-05-05', 'Vencida'),
    ('CC-2024-07', 'Construcciones Valle', 'FT-2024-07', 12744.00, 6372.00, 6372.00, '2024-08-04', 'Parcial'),
    ('CC-2024-08', 'Comercial Andina', 'FT-2024-08', 23246.00, 0.00, 23246.00, '2024-09-04', 'Vencida'),
    ('CC-2024-12', 'Agroexport Perú', 'FT-2024-12', 25960.00, 0.00, 25960.00, '2025-01-04', 'Vencida'),
    ('CC-2025-02', 'Textiles Lima', 'FT-2025-02', 21594.00, 0.00, 21594.00, '2025-03-07', 'Vencida'),
    ('CC-2025-06', 'Construcciones Valle', 'FT-2025-06', 13452.00, 0.00, 13452.00, '2025-07-05', 'Vencida'),
    ('CC-2025-07', 'Comercial Andina', 'FT-2025-07', 11918.00, 5959.00, 5959.00, '2025-08-04', 'Parcial'),
    ('CC-2026-02', 'Agroexport Perú', 'FT-2026-02', 12626.00, 0.00, 12626.00, '2026-03-07', 'Vencida'),
    ('CC-2026-09', 'Textiles Lima', 'FT-2026-09', 28202.00, 0.00, 28202.00, '2026-10-05', 'Vencida'),
    ('CC-2026-11', 'Distribuciones Sol', 'FT-2026-11', 18290.00, 0.00, 18290.00, '2026-12-05', 'Pendiente')
on conflict (receivable_id) do nothing;

-- ----------------------------------------------------------------------------
-- 4. Seguridad a nivel de fila (opcional)
-- ----------------------------------------------------------------------------
-- Habilita RLS y permite solo lectura de estas tres tablas. Es lo recomendable si
-- el agente se conecta con la clave anónima (anon). Con la clave service_role las
-- políticas no aplican. Comenta este bloque si tu agente usará service_role.
alter table public.invoices    enable row level security;
alter table public.expenses    enable row level security;
alter table public.receivables enable row level security;

drop policy if exists vadexa_lectura_invoices on public.invoices;
create policy vadexa_lectura_invoices on public.invoices
    for select to anon, authenticated using (true);

drop policy if exists vadexa_lectura_expenses on public.expenses;
create policy vadexa_lectura_expenses on public.expenses
    for select to anon, authenticated using (true);

drop policy if exists vadexa_lectura_receivables on public.receivables;
create policy vadexa_lectura_receivables on public.receivables
    for select to anon, authenticated using (true);

-- ----------------------------------------------------------------------------
-- 5. Función de consulta que usa el agente
-- ----------------------------------------------------------------------------
-- El backend del chat la invoca por RPC:
--   POST https://<tu-proyecto>.supabase.co/rest/v1/rpc/buscar_datos_financieros
--   Headers: apikey: <clave>  |  Authorization: Bearer <clave>
--   Body:    {"tipo": "facturas", "filtro": "2024"}
--
-- Devuelve {"tipo": ..., "cantidad": n, "records": [...]} con un máximo de 25 filas.
-- El filtro admite varias palabras: un registro se devuelve solo si TODAS aparecen en
-- alguna de sus columnas. Así "combustible 2025" acota por categoría y por año a la vez.
-- Al ser "security definer" se ejecuta con los permisos del propietario, por lo que
-- funciona aunque RLS esté activo y no requiere dar acceso directo a las tablas.
create or replace function public.buscar_datos_financieros(tipo text, filtro text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
    -- Una palabra por entrada, en minúsculas. Si el filtro viene vacío la lista queda
    -- en NULL, unnest no devuelve filas y ningún registro se descarta.
    patrones text[];
    datos    jsonb;
begin
    select array_agg(lower(btrim(t)))
    into patrones
    from unnest(string_to_array(coalesce(filtro, ''), ' ')) as p(t)
    where btrim(t) <> '';

    if tipo = 'facturas' then
        select coalesce(jsonb_agg(to_jsonb(fila) order by fila.issue_date desc), '[]'::jsonb)
        into datos
        from (
            select i.invoice_id, i.customer, i.issue_date, i.due_date,
                   i.subtotal, i.tax, i.total, i.currency, i.status
            from public.invoices i
            where not exists (
                select 1
                from unnest(patrones) as p(t)
                where position(t in lower(concat_ws(' ', i.invoice_id, i.customer, i.status,
                                                    i.currency, i.issue_date::text, i.due_date::text,
                                                    i.subtotal::text, i.tax::text, i.total::text))) = 0
            )
            limit 25
        ) fila;

    elsif tipo = 'gastos' then
        select coalesce(jsonb_agg(to_jsonb(fila) order by fila.expense_date desc), '[]'::jsonb)
        into datos
        from (
            select e.expense_id, e.category, e.description, e.amount,
                   e.expense_date, e.payment_method, e.vehicle_plate
            from public.expenses e
            where not exists (
                select 1
                from unnest(patrones) as p(t)
                where position(t in lower(concat_ws(' ', e.expense_id, e.category, e.description,
                                                    e.payment_method, e.vehicle_plate,
                                                    e.amount::text, e.expense_date::text))) = 0
            )
            limit 25
        ) fila;

    elsif tipo = 'cuentas_por_cobrar' then
        select coalesce(jsonb_agg(to_jsonb(fila) order by fila.due_date), '[]'::jsonb)
        into datos
        from (
            select r.receivable_id, r.customer, r.invoice_id, r.amount,
                   r.paid_amount, r.balance, r.due_date, r.status
            from public.receivables r
            where not exists (
                select 1
                from unnest(patrones) as p(t)
                where position(t in lower(concat_ws(' ', r.receivable_id, r.customer, r.invoice_id,
                                                    r.status, r.amount::text, r.paid_amount::text,
                                                    r.balance::text, r.due_date::text))) = 0
            )
            limit 25
        ) fila;

    else
        return jsonb_build_object(
            'error', 'Tipo de consulta no permitido.',
            'cantidad', 0,
            'records', '[]'::jsonb
        );
    end if;

    return jsonb_build_object(
        'tipo', tipo,
        'cantidad', jsonb_array_length(datos),
        'records', datos
    );
end;
$$;

grant execute on function public.buscar_datos_financieros(text, text) to anon, authenticated;

-- Refresca la caché de esquema de PostgREST (la API REST de Supabase) para que la
-- función quede disponible de inmediato.
notify pgrst, 'reload schema';

-- ----------------------------------------------------------------------------
-- Resumen de la carga
-- ----------------------------------------------------------------------------
-- invoices       47 filas
-- expenses       94 filas
-- receivables    11 filas
--
-- Consultas equivalentes a las que hace el agente:
--   select * from public.invoices    where issue_date::text like '%2024%' or due_date::text like '%2024%';
--   select * from public.expenses    where expense_date::text like '%2024%';
--   select * from public.receivables where status in ('Pendiente', 'Parcial', 'Vencida');
