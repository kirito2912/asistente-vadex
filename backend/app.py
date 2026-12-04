"""
API del Asistente Empresarial VADEXA para agentes existentes en Microsoft Foundry.

Este backend expone únicamente la API JSON que consume el frontend (carpeta
hermana frontend/, desplegada por separado en Vercel). Los agentes se agregan
editando AGENTS en este archivo, no desde la interfaz.
El historial y los datos operativos se guardan en el SQLite local.
Los datos financieros se leen de Supabase cuando SUPABASE_URL y SUPABASE_KEY están
definidos; en caso contrario se usan los datos de demostración del SQLite local.
"""

import json
import logging
import os
import random
import sqlite3
import uuid
from datetime import date, datetime, timedelta, timezone

from dotenv import load_dotenv
from flask import Flask, jsonify, request
from flask_cors import CORS
import requests

from azure.ai.projects import AIProjectClient
from azure.identity import ClientSecretCredential, InteractiveBrowserCredential

# ---------------------------------------------------------------------------
# 1. Configuración inicial
# ---------------------------------------------------------------------------

load_dotenv()

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
)
logger = logging.getLogger("vadexa")

# Endpoint del proyecto de Microsoft Foundry (Azure AI Foundry)
FOUNDRY_PROJECT_ENDPOINT = os.getenv("FOUNDRY_PROJECT_ENDPOINT", "").strip()

# Supabase (PostgreSQL) para los datos financieros del agente de Administración y Finanzas.
# Si ambas variables están definidas, la búsqueda financiera se resuelve en Supabase;
# si no, se usa la base SQLite local de demostración.
SUPABASE_URL = os.getenv("SUPABASE_URL", "").strip().rstrip("/")
SUPABASE_KEY = os.getenv("SUPABASE_KEY", "").strip()

# Orígenes permitidos para CORS. El frontend se despliega aparte (Vercel), por lo
# que el navegador hace peticiones cruzadas a esta API. Usa "*" durante las
# pruebas o una lista separada por comas con dominios exactos.
ALLOWED_ORIGINS = [
    origin.strip()
    for origin in os.getenv("ALLOWED_ORIGINS", "*").split(",")
    if origin.strip()
]

app = Flask(__name__)
CORS(app, resources={r"/api/*": {"origins": ALLOWED_ORIGINS}})

# Los agentes ya creados en Foundry se registran únicamente en este código.
# Para incorporar otro, agrega una entrada a AGENTS.
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DATABASE_PATH = os.getenv("DATABASE_PATH", os.path.join(BASE_DIR, "vadexa.sqlite3"))
AGENTS = {
    "agente1": {
        "display_name": "Operaciones – Servicios y Flota",
        "agent_name": os.getenv("AGENT_1_NAME", "VADEXA-Operaciones").strip(),
        "description": "Servicios, vehículos y conductores",
        "icon": "🚚",
        "operational_database": True,
    },
    "agente2": {
        "display_name": "Administración y Finanzas",
        "agent_name": os.getenv("AGENT_2_NAME", "VADEXA-Finanzas").strip(),
        "description": "Facturación, gastos y cuentas por cobrar",
        "icon": "📊",
        "operational_database": False,
        "financial_database": True,
    },
}

# Configura esta misma función en el agente persistido de Foundry; no se envía como override.
OPERATION_TOOL = {
    "type": "function",
    "name": "buscar_datos_operativos",
    "description": (
        "Consulta datos actuales y de solo lectura de la base de datos VADEXA. "
        "Úsala para preguntas sobre vehículos, conductores o servicios. "
        "No inventes datos si la búsqueda no devuelve resultados."
    ),
    "parameters": {
        "type": "object",
        "properties": {
            "tipo": {
                "type": "string",
                "enum": ["vehiculos", "conductores", "servicios"],
                "description": "Tipo de dato que se debe consultar.",
            },
            "filtro": {
                "type": "string",
                "description": "Texto para buscar placa, nombre, ruta, estado o cliente.",
            },
        },
        "required": ["tipo", "filtro"],
        "additionalProperties": False,
    },
    "strict": False,
}

# Configura esta misma función en el agente persistido de Foundry; no se envía como override.
FINANCE_TOOL = {
    "type": "function",
    "name": "buscar_datos_financieros",
    "description": (
        "Consulta datos actuales y de solo lectura del área financiera de VADEXA. "
        "Úsala para preguntas sobre facturas, gastos y cuentas por cobrar. "
        "No inventes datos si la búsqueda no devuelve resultados."
    ),
    "parameters": {
        "type": "object",
        "properties": {
            "tipo": {
                "type": "string",
                "enum": ["facturas", "gastos", "cuentas_por_cobrar"],
                "description": "Tipo de dato financiero que se debe consultar.",
            },
            "filtro": {
                "type": "string",
                "description": (
                    "Texto para buscar número de documento, cliente, categoría, "
                    "estado, método de pago o fecha."
                ),
            },
        },
        "required": ["tipo", "filtro"],
        "additionalProperties": False,
    },
    "strict": False,
}


# ---------------------------------------------------------------------------
# Cliente de Microsoft Foundry (inicialización perezosa)
# ---------------------------------------------------------------------------

_project_client = None


def _build_credential():
    """Elige la credencial de Azure según el entorno.

    En un servidor sin navegador (Render) se usa un principal de servicio con
    AZURE_TENANT_ID, AZURE_CLIENT_ID y AZURE_CLIENT_SECRET. En local, si esas
    variables no están definidas, se mantiene el inicio de sesión interactivo.
    """
    tenant_id = os.getenv("AZURE_TENANT_ID", "").strip()
    client_id = os.getenv("AZURE_CLIENT_ID", "").strip()
    client_secret = os.getenv("AZURE_CLIENT_SECRET", "").strip()
    if tenant_id and client_id and client_secret:
        logger.info("Autenticación en Foundry: principal de servicio (client secret).")
        return ClientSecretCredential(
            tenant_id=tenant_id,
            client_id=client_id,
            client_secret=client_secret,
        )
    logger.info("Autenticación en Foundry: inicio de sesión interactivo (navegador).")
    return InteractiveBrowserCredential(tenant_id=tenant_id or None)


def get_project_client():
    global _project_client
    if _project_client is None:
        if not FOUNDRY_PROJECT_ENDPOINT:
            raise RuntimeError("Configura FOUNDRY_PROJECT_ENDPOINT en el archivo .env.")
        _project_client = AIProjectClient(
            endpoint=FOUNDRY_PROJECT_ENDPOINT,
            credential=_build_credential(),
        )
    return _project_client


def _now():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def get_connection():
    connection = sqlite3.connect(DATABASE_PATH, timeout=15)
    connection.row_factory = sqlite3.Row
    connection.execute("PRAGMA foreign_keys = ON")
    return connection


def _demo_finance_records():
    """Genera facturas, gastos y cuentas por cobrar ficticias para los últimos cuatro años.

    El conjunto es determinista (semilla fija) y se mantiene por debajo del límite de
    25 filas de las consultas del agente, de modo que un año completo siempre se puede
    recuperar con un único filtro.
    """
    rng = random.Random(20261128)
    customers = [
        "Comercial Andina",
        "Alimentos del Norte",
        "Minerales del Sur",
        "Textiles Lima",
        "Agroexport Perú",
        "Distribuciones Sol",
        "Farmacéutica Vida",
        "Construcciones Valle",
    ]
    routes = ["Lima-Arequipa", "Lima-Cusco", "Trujillo-Chiclayo", "Lima-Piura", "Arequipa-Lima"]
    plates = ["VXA-101", "VXA-102", "VXA-103", "VXA-104", "VXA-105", "VXA-106", "VXA-107"]
    expense_catalog = [
        ("Combustible", "Diesel para la ruta {}", 4800.0, 7200.0, "Transferencia", "route"),
        ("Mantenimiento", "Mantenimiento preventivo de {}", 900.0, 3600.0, "Transferencia", "plate"),
        ("Peajes", "Peajes de la ruta {}", 600.0, 1800.0, "Efectivo", "route"),
        ("Planilla", "Planilla operativa del periodo {}", 26000.0, 29000.0, "Transferencia", "period"),
        ("Seguros", "Póliza de la flota del periodo {}", 4800.0, 5600.0, "Transferencia", "period"),
        ("Administrativo", "Servicios administrativos del periodo {}", 1200.0, 2600.0, "Tarjeta", "period"),
    ]
    today = datetime.now(timezone.utc).date()
    invoices, expenses, receivables = [], [], []

    for year in range(today.year - 3, today.year + 1):
        last_month = today.month if year == today.year else 12
        expense_number = 0
        for month in range(1, last_month + 1):
            period = "%04d-%02d" % (year, month)
            customer = customers[(year + month) % len(customers)]

            subtotal = float(round(rng.uniform(6000, 26000) / 100) * 100)
            tax = round(subtotal * 0.18, 2)
            total = round(subtotal + tax, 2)
            issued = date(year, month, 5)
            due = issued + timedelta(days=30)
            if due >= today:
                status = "Pendiente"
            else:
                status = rng.choice(
                    ["Pagada", "Pagada", "Pagada", "Pagada", "Vencida", "Vencida", "Anulada"]
                )
            invoice_id = "FT-%d-%02d" % (year, month)
            invoices.append((
                invoice_id, customer, issued.isoformat(), due.isoformat(),
                subtotal, tax, total, "PEN", status,
            ))

            if status in ("Pendiente", "Vencida"):
                paid = round(total * rng.choice([0.0, 0.0, 0.0, 0.5]), 2)
                receivables.append((
                    "CC-%d-%02d" % (year, month), customer, invoice_id, total, paid,
                    round(total - paid, 2), due.isoformat(),
                    "Vencida" if status == "Vencida" and not paid
                    else ("Parcial" if paid else "Pendiente"),
                ))

            for _ in range(2):
                category, template, low, high, method, kind = (
                    expense_catalog[expense_number % len(expense_catalog)]
                )
                if kind == "route":
                    detail = rng.choice(routes)
                    vehicle = rng.choice(plates)
                elif kind == "plate":
                    detail = rng.choice(plates)
                    vehicle = detail
                else:
                    detail = period
                    vehicle = None
                expense_number += 1
                expenses.append((
                    "GS-%d-%03d" % (year, expense_number),
                    category,
                    template.format(detail),
                    float(round(rng.uniform(low, high) / 10) * 10),
                    date(year, month, rng.randint(3, 27)).isoformat(),
                    method,
                    vehicle,
                ))

    return invoices, expenses, receivables


def init_database():
    """Crea historial, tablas operativas y financieras con datos ficticios de demostración."""
    os.makedirs(os.path.dirname(os.path.abspath(DATABASE_PATH)), exist_ok=True)
    with get_connection() as db:
        db.executescript(
            """
            CREATE TABLE IF NOT EXISTS conversations (
                id TEXT PRIMARY KEY,
                agent_key TEXT NOT NULL,
                title TEXT NOT NULL,
                foundry_response_id TEXT,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_conversations_agent_updated
                ON conversations(agent_key, updated_at DESC);
            CREATE TABLE IF NOT EXISTS messages (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                conversation_id TEXT NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
                role TEXT NOT NULL CHECK(role IN ('user', 'assistant')),
                content TEXT NOT NULL,
                created_at TEXT NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_messages_conversation
                ON messages(conversation_id, id);
            CREATE TABLE IF NOT EXISTS vehicles (
                plate TEXT PRIMARY KEY,
                vehicle_type TEXT NOT NULL,
                status TEXT NOT NULL,
                capacity_tons REAL NOT NULL,
                current_city TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS drivers (
                driver_id INTEGER PRIMARY KEY,
                driver_name TEXT NOT NULL,
                license_type TEXT NOT NULL,
                status TEXT NOT NULL,
                base_city TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS services (
                service_id TEXT PRIMARY KEY,
                customer TEXT NOT NULL,
                origin TEXT NOT NULL,
                destination TEXT NOT NULL,
                status TEXT NOT NULL,
                vehicle_plate TEXT NOT NULL,
                driver_name TEXT NOT NULL,
                scheduled_date TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS invoices (
                invoice_id TEXT PRIMARY KEY,
                customer TEXT NOT NULL,
                issue_date TEXT NOT NULL,
                due_date TEXT NOT NULL,
                subtotal REAL NOT NULL,
                tax REAL NOT NULL,
                total REAL NOT NULL,
                currency TEXT NOT NULL DEFAULT 'PEN',
                status TEXT NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_invoices_customer
                ON invoices(customer, issue_date DESC);
            CREATE TABLE IF NOT EXISTS expenses (
                expense_id TEXT PRIMARY KEY,
                category TEXT NOT NULL,
                description TEXT NOT NULL,
                amount REAL NOT NULL,
                expense_date TEXT NOT NULL,
                payment_method TEXT NOT NULL,
                vehicle_plate TEXT
            );
            CREATE INDEX IF NOT EXISTS idx_expenses_date
                ON expenses(expense_date DESC);
            CREATE TABLE IF NOT EXISTS receivables (
                receivable_id TEXT PRIMARY KEY,
                customer TEXT NOT NULL,
                invoice_id TEXT NOT NULL REFERENCES invoices(invoice_id),
                amount REAL NOT NULL,
                paid_amount REAL NOT NULL DEFAULT 0,
                balance REAL NOT NULL,
                due_date TEXT NOT NULL,
                status TEXT NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_receivables_customer
                ON receivables(customer, due_date);
            """
        )

        vehicles = [
            ("VXA-101", "Tractocamión", "Disponible", 32, "Lima"),
            ("VXA-102", "Camión rígido", "En ruta", 12, "Arequipa"),
            ("VXA-103", "Tractocamión", "Mantenimiento", 30, "Lima"),
            ("VXA-104", "Camión rígido", "Disponible", 10, "Trujillo"),
            ("VXA-105", "Furgón", "En ruta", 5, "Cusco"),
            ("VXA-106", "Tractocamión", "Disponible", 32, "Piura"),
            ("VXA-107", "Camión rígido", "Disponible", 15, "Lima"),
            ("VXA-108", "Furgón", "Mantenimiento", 4, "Chiclayo"),
        ]
        drivers = [
            (1, "Luis Ramírez", "A-IIIc", "Disponible", "Lima"),
            (2, "María Torres", "A-IIIc", "En servicio", "Arequipa"),
            (3, "Carlos Mendoza", "A-IIIb", "Disponible", "Trujillo"),
            (4, "Ana Salazar", "A-IIIc", "Descanso", "Lima"),
            (5, "Jorge Paredes", "A-IIIb", "En servicio", "Cusco"),
            (6, "Rosa Castillo", "A-IIIc", "Disponible", "Piura"),
            (7, "Diego Flores", "A-IIIb", "Disponible", "Lima"),
            (8, "Elena Vargas", "A-IIIc", "En servicio", "Chiclayo"),
        ]
        services = [
            ("SV-2401", "Comercial Andina", "Lima", "Arequipa", "En tránsito", "VXA-102", "María Torres", "2026-11-27"),
            ("SV-2402", "Alimentos del Norte", "Trujillo", "Chiclayo", "Programado", "VXA-104", "Carlos Mendoza", "2026-11-28"),
            ("SV-2403", "Minerales del Sur", "Lima", "Cusco", "Programado", "VXA-105", "Jorge Paredes", "2026-11-28"),
            ("SV-2404", "Textiles Lima", "Lima", "Piura", "Programado", "VXA-106", "Rosa Castillo", "2026-11-29"),
            ("SV-2405", "Agroexport Perú", "Chiclayo", "Lima", "Completado", "VXA-107", "Diego Flores", "2026-11-26"),
            ("SV-2406", "Distribuciones Sol", "Arequipa", "Lima", "En tránsito", "VXA-101", "Luis Ramírez", "2026-11-27"),
            ("SV-2407", "Farmacéutica Vida", "Lima", "Trujillo", "Programado", "VXA-104", "Carlos Mendoza", "2026-11-30"),
            ("SV-2408", "Construcciones Valle", "Piura", "Lima", "Programado", "VXA-106", "Rosa Castillo", "2026-12-01"),
        ]
        db.executemany("INSERT OR IGNORE INTO vehicles VALUES (?, ?, ?, ?, ?)", vehicles)
        db.executemany("INSERT OR IGNORE INTO drivers VALUES (?, ?, ?, ?, ?)", drivers)
        db.executemany("INSERT OR IGNORE INTO services VALUES (?, ?, ?, ?, ?, ?, ?, ?)", services)

        # La base financiera es de demostración: se regenera en cada arranque para que
        # el conjunto de cuatro años quede siempre completo y sin registros duplicados.
        db.execute("DELETE FROM receivables")
        db.execute("DELETE FROM expenses")
        db.execute("DELETE FROM invoices")
        invoices, expenses, receivables = _demo_finance_records()
        db.executemany("INSERT INTO invoices VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)", invoices)
        db.executemany("INSERT INTO expenses VALUES (?, ?, ?, ?, ?, ?, ?)", expenses)
        db.executemany("INSERT INTO receivables VALUES (?, ?, ?, ?, ?, ?, ?, ?)", receivables)


init_database()


def _query_operational_database(arguments):
    """Busca en tablas permitidas con consultas parametrizadas y solo lectura."""
    kind = arguments.get("tipo")
    search = f"%{str(arguments.get('filtro') or '').strip()}%"
    queries = {
        "vehiculos": (
            "SELECT plate, vehicle_type, status, capacity_tons, current_city "
            "FROM vehicles WHERE plate LIKE ? OR vehicle_type LIKE ? "
            "OR status LIKE ? OR current_city LIKE ? ORDER BY plate LIMIT 25",
            (search,) * 4,
        ),
        "conductores": (
            "SELECT driver_name, license_type, status, base_city FROM drivers "
            "WHERE driver_name LIKE ? OR license_type LIKE ? OR status LIKE ? "
            "OR base_city LIKE ? ORDER BY driver_name LIMIT 25",
            (search,) * 4,
        ),
        "servicios": (
            "SELECT service_id, customer, origin, destination, status, vehicle_plate, "
            "driver_name, scheduled_date FROM services WHERE service_id LIKE ? "
            "OR customer LIKE ? OR origin LIKE ? OR destination LIKE ? OR status LIKE ? "
            "OR vehicle_plate LIKE ? OR driver_name LIKE ? OR scheduled_date LIKE ? "
            "ORDER BY scheduled_date LIMIT 25",
            (search,) * 8,
        ),
    }
    if kind not in queries:
        return {"error": "Tipo de consulta no permitido.", "records": []}
    sql, params = queries[kind]
    with get_connection() as db:
        records = [dict(row) for row in db.execute(sql, params).fetchall()]
    return {"tipo": kind, "cantidad": len(records), "records": records}


def _query_financial_database_supabase(arguments):
    """Ejecuta la búsqueda financiera en Supabase mediante la función RPC de solo lectura."""
    try:
        response = requests.post(
            f"{SUPABASE_URL}/rest/v1/rpc/buscar_datos_financieros",
            headers={
                "apikey": SUPABASE_KEY,
                "Authorization": f"Bearer {SUPABASE_KEY}",
                "Content-Type": "application/json",
            },
            json={
                "tipo": str(arguments.get("tipo") or ""),
                "filtro": str(arguments.get("filtro") or ""),
            },
            timeout=15,
        )
        response.raise_for_status()
    except requests.RequestException as err:
        logger.error("Error al consultar Supabase: %s", err)
        return {
            "error": "No se pudo consultar la base de datos financiera.",
            "detalle": f"{type(err).__name__}: {err}",
            "records": [],
        }
    return response.json()


def _query_financial_database(arguments):
    """Busca en las tablas financieras, en Supabase si está configurado o en la base local."""
    if SUPABASE_URL and SUPABASE_KEY:
        return _query_financial_database_supabase(arguments)
    kind = arguments.get("tipo")
    search = f"%{str(arguments.get('filtro') or '').strip()}%"
    queries = {
        "facturas": (
            "SELECT invoice_id, customer, issue_date, due_date, subtotal, tax, total, "
            "currency, status FROM invoices WHERE invoice_id LIKE ? OR customer LIKE ? "
            "OR status LIKE ? OR issue_date LIKE ? OR due_date LIKE ? "
            "ORDER BY issue_date DESC LIMIT 25",
            (search,) * 5,
        ),
        "gastos": (
            "SELECT expense_id, category, description, amount, expense_date, payment_method, "
            "vehicle_plate FROM expenses WHERE expense_id LIKE ? OR category LIKE ? "
            "OR description LIKE ? OR expense_date LIKE ? OR payment_method LIKE ? "
            "OR vehicle_plate LIKE ? ORDER BY expense_date DESC LIMIT 25",
            (search,) * 6,
        ),
        "cuentas_por_cobrar": (
            "SELECT receivable_id, customer, invoice_id, amount, paid_amount, balance, "
            "due_date, status FROM receivables WHERE receivable_id LIKE ? OR customer LIKE ? "
            "OR invoice_id LIKE ? OR status LIKE ? OR due_date LIKE ? "
            "ORDER BY due_date LIMIT 25",
            (search,) * 5,
        ),
    }
    if kind not in queries:
        return {"error": "Tipo de consulta no permitido.", "records": []}
    sql, params = queries[kind]
    with get_connection() as db:
        records = [dict(row) for row in db.execute(sql, params).fetchall()]
    return {"tipo": kind, "cantidad": len(records), "records": records}


def _response_text_and_calls(response):
    text = getattr(response, "output_text", "") or ""
    calls = [
        item for item in (getattr(response, "output", None) or [])
        if getattr(item, "type", None) == "function_call"
    ]
    return text, calls


def _tool_handlers(agent):
    """Herramientas de datos locales que este agente tiene permitido ejecutar."""
    handlers = {}
    if agent.get("operational_database"):
        handlers["buscar_datos_operativos"] = _query_operational_database
    if agent.get("financial_database"):
        handlers["buscar_datos_financieros"] = _query_financial_database
    return handlers


def _ask_foundry(agent, message, previous_response_id=None):
    """Invoca el agente y ejecuta las llamadas a sus herramientas de datos."""
    client = get_project_client().get_openai_client(agent_name=agent["agent_name"])
    # Las herramientas del agente persistido se configuran en Foundry, no por respuesta.
    handlers = _tool_handlers(agent)
    params = {"input": message, "store": True}
    if previous_response_id:
        params["previous_response_id"] = previous_response_id
    response = client.responses.create(**params)

    for _ in range(4):
        _, calls = _response_text_and_calls(response)
        if not calls:
            break
        outputs = []
        for call in calls:
            try:
                handler = handlers.get(call.name)
                if handler is None:
                    result = {"error": "Herramienta no permitida."}
                else:
                    result = handler(json.loads(call.arguments or "{}"))
            except (TypeError, json.JSONDecodeError) as exc:
                result = {"error": f"Argumentos de búsqueda inválidos: {exc}"}
            outputs.append({
                "type": "function_call_output",
                "call_id": call.call_id,
                "output": json.dumps(result, ensure_ascii=False),
            })
        next_params = {
            "input": outputs,
            "previous_response_id": response.id,
            "store": True,
        }
        response = client.responses.create(**next_params)

    text, remaining_calls = _response_text_and_calls(response)
    if remaining_calls and not text:
        raise RuntimeError("El agente superó el límite de consultas a la base de datos.")
    return text.strip() or "Sin respuesta", response.id


def _conversation_row(db, conversation_id):
    return db.execute(
        "SELECT id, agent_key, title, created_at, updated_at "
        "FROM conversations WHERE id = ?",
        (conversation_id,),
    ).fetchone()


# ---------------------------------------------------------------------------
# 5. Rutas de la aplicación
# ---------------------------------------------------------------------------

@app.get("/")
def inicio():
    """Estado del servicio (útil para el health check de Render)."""
    return jsonify({
        "servicio": "Asistente Empresarial VADEXA - API",
        "estado": "ok",
        "origen_datos_financieros": (
            "Supabase" if SUPABASE_URL and SUPABASE_KEY else "SQLite local (demostración)"
        ),
        "agentes": {
            key: value["agent_name"] for key, value in AGENTS.items()
        },
    })


@app.get("/api/agents")
def list_agents():
    """Los agentes se leen de la configuración de código AGENTS."""
    return jsonify({
        "agents": [
            {
                "key": key,
                "display_name": agent["display_name"],
                "description": agent["description"],
                "icon": agent["icon"],
            }
            for key, agent in AGENTS.items()
        ]
    })


@app.get("/api/test-supabase")
def test_supabase():
    """Endpoint de diagnóstico: prueba la conexión a Supabase y devuelve el detalle."""
    if not (SUPABASE_URL and SUPABASE_KEY):
        return jsonify({"ok": False, "error": "SUPABASE_URL o SUPABASE_KEY no están definidos."})
    try:
        response = requests.post(
            f"{SUPABASE_URL}/rest/v1/rpc/buscar_datos_financieros",
            headers={
                "apikey": SUPABASE_KEY,
                "Authorization": f"Bearer {SUPABASE_KEY}",
                "Content-Type": "application/json",
            },
            json={"tipo": "gastos", "filtro": "combustible 2025"},
            timeout=20,
        )
        body = response.text[:500]
        return jsonify({
            "ok": response.ok,
            "status_code": response.status_code,
            "url": SUPABASE_URL,
            "key_prefix": SUPABASE_KEY[:20] + "...",
            "response": body,
        })
    except requests.RequestException as err:
        return jsonify({
            "ok": False,
            "url": SUPABASE_URL,
            "key_prefix": SUPABASE_KEY[:20] + "...",
            "error": f"{type(err).__name__}: {err}",
        })


@app.get("/api/conversations")
def list_conversations():
    agent_key = request.args.get("agent", "").strip()
    if agent_key not in AGENTS:
        return jsonify({"error": "Agente no válido"}), 400
    with get_connection() as db:
        rows = db.execute(
            "SELECT id, agent_key, title, created_at, updated_at "
            "FROM conversations WHERE agent_key = ? ORDER BY updated_at DESC",
            (agent_key,),
        ).fetchall()
    return jsonify({"conversations": [dict(row) for row in rows]})


@app.post("/api/conversations")
def create_conversation():
    data = request.get_json(silent=True) or {}
    agent_key = str(data.get("agent", "")).strip()
    if agent_key not in AGENTS:
        return jsonify({"error": "Agente no válido"}), 400
    conversation_id = str(uuid.uuid4())
    timestamp = _now()
    with get_connection() as db:
        db.execute(
            "INSERT INTO conversations (id, agent_key, title, created_at, updated_at) "
            "VALUES (?, ?, ?, ?, ?)",
            (conversation_id, agent_key, "Nueva conversación", timestamp, timestamp),
        )
    return jsonify({
        "id": conversation_id,
        "agent_key": agent_key,
        "title": "Nueva conversación",
        "created_at": timestamp,
        "updated_at": timestamp,
        "messages": [],
    }), 201


@app.get("/api/conversations/<conversation_id>")
def get_conversation(conversation_id):
    with get_connection() as db:
        conversation = _conversation_row(db, conversation_id)
        if conversation is None:
            return jsonify({"error": "No se encontró la conversación"}), 404
        messages = db.execute(
            "SELECT role, content, created_at FROM messages "
            "WHERE conversation_id = ? ORDER BY id",
            (conversation_id,),
        ).fetchall()
    return jsonify({
        **dict(conversation),
        "messages": [dict(row) for row in messages],
    })


@app.delete("/api/conversations/<conversation_id>")
def delete_conversation(conversation_id):
    with get_connection() as db:
        cursor = db.execute(
            "DELETE FROM conversations WHERE id = ?", (conversation_id,)
        )
        if cursor.rowcount == 0:
            return jsonify({"error": "No se encontró la conversación"}), 404
    return jsonify({"ok": True})


@app.post("/api/chat")
def chat():
    data = request.get_json(silent=True) or {}
    agent_key = str(data.get("agent", "")).strip()
    message = data.get("message")
    conversation_id = str(data.get("conversation_id", "")).strip()
    if agent_key not in AGENTS:
        return jsonify({"error": "Agente no válido"}), 400
    if not isinstance(message, str) or not message.strip():
        return jsonify({"error": "Mensaje no válido"}), 400
    message = message.strip()

    if not conversation_id:
        conversation_id = str(uuid.uuid4())
        timestamp = _now()
        with get_connection() as db:
            db.execute(
                "INSERT INTO conversations (id, agent_key, title, created_at, updated_at) "
                "VALUES (?, ?, ?, ?, ?)",
                (conversation_id, agent_key, "Nueva conversación", timestamp, timestamp),
            )

    with get_connection() as db:
        conversation = db.execute(
            "SELECT agent_key, title, foundry_response_id "
            "FROM conversations WHERE id = ?",
            (conversation_id,),
        ).fetchone()
    if conversation is None or conversation["agent_key"] != agent_key:
        return jsonify({"error": "La conversación no pertenece a este agente."}), 400

    try:
        reply, response_id = _ask_foundry(
            AGENTS[agent_key],
            message,
            previous_response_id=conversation["foundry_response_id"],
        )
    except RuntimeError as err:
        logger.error("Configuración o respuesta de Foundry: %s", err)
        return jsonify({"error": str(err)}), 500
    except Exception as err:
        logger.exception("Error al consultar Foundry")
        return jsonify({
            "error": (
                "No se pudo consultar el agente. Revisa el endpoint, "
                "permisos y nombre del agente."
            ),
            "detalle": f"{type(err).__name__}: {err}",
        }), 502

    timestamp = _now()
    title = conversation["title"]
    if title == "Nueva conversación":
        title = message.replace("\n", " ")[:60].strip() or "Nueva conversación"
    with get_connection() as db:
        db.executemany(
            "INSERT INTO messages (conversation_id, role, content, created_at) "
            "VALUES (?, ?, ?, ?)",
            [
                (conversation_id, "user", message, timestamp),
                (conversation_id, "assistant", reply, timestamp),
            ],
        )
        db.execute(
            "UPDATE conversations SET title = ?, foundry_response_id = ?, updated_at = ? "
            "WHERE id = ?",
            (title, response_id, timestamp, conversation_id),
        )

    return jsonify({
        "reply": reply,
        "conversation_id": conversation_id,
        "title": title,
    })


# ---------------------------------------------------------------------------
# 6. Arranque
# ---------------------------------------------------------------------------

if __name__ == "__main__":
    port = int(os.getenv("PORT", "5000"))
    debug = os.getenv("FLASK_DEBUG", "").strip().lower() in {"1", "true", "yes"}
    logger.info("Asistente Empresarial VADEXA iniciando en el puerto %s", port)
    logger.info(
        "Origen de los datos financieros: %s",
        "Supabase" if SUPABASE_URL and SUPABASE_KEY else "SQLite local (demostración)",
    )
    # host 0.0.0.0 permite el acceso desde otros dispositivos de la red (celular)
    app.run(host="0.0.0.0", port=port, debug=debug)
