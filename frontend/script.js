/* ==========================================================================
   Asistente Empresarial VADEXA
   - Agentes configurados en código
   - Historial y contexto separados por conversación
   ========================================================================== */

(function () {
    "use strict";

    // URL base del backend. Se define en config.js (window.VADEXA_API_BASE_URL).
    // Permite apuntar a un servidor distinto (por ejemplo, el backend en Render).
    const API_BASE = String(window.VADEXA_API_BASE_URL || "").replace(/\/+$/, "");

    // -----------------------------------------------------------------
    // Referencias al DOM
    // -----------------------------------------------------------------
    const messagesBox   = document.getElementById("messages");
    const chatForm      = document.getElementById("chat-form");
    const messageInput  = document.getElementById("message-input");
    const sendButton    = document.getElementById("send-button");
    const agentList     = document.getElementById("agent-list");
    const conversationList = document.getElementById("conversation-list");
    const chatAgentName = document.getElementById("chat-agent-name");
    const chatTitle     = document.getElementById("chat-title");
    const newConversationBtn = document.getElementById("new-conversation");

    // -----------------------------------------------------------------
    // Estado de la aplicación
    // -----------------------------------------------------------------
    let agents        = [];        // Lista de agentes registrados
    let selectedAgent = null;      // Clave del agente activo
    let activeConversationId = null;
    let isWaiting     = false;

    // -----------------------------------------------------------------
    // Utilidades de render del chat
    // -----------------------------------------------------------------

    /**
     * Agrega un mensaje al área de chat.
     * @param {string} text   - Contenido del mensaje.
     * @param {string} type   - "user" | "agent" | "error".
     * @param {string} author - Etiqueta del autor (opcional).
     */
    function addMessage(text, type, author) {
        const message = document.createElement("div");
        message.className = "message " + type;

        if (author) {
            const meta = document.createElement("span");
            meta.className = "message-meta";
            meta.textContent = author;
            message.appendChild(meta);
        }

        // textContent evita inyección de HTML
        message.appendChild(document.createTextNode(text));
        messagesBox.appendChild(message);
        scrollToBottom();
        return message;
    }

    /** Muestra el indicador "Escribiendo...". */
    function showTyping() {
        const typing = document.createElement("div");
        typing.className = "typing";
        typing.id = "typing-indicator";

        for (let i = 0; i < 3; i++) {
            typing.appendChild(document.createElement("span"));
        }

        const text = document.createElement("span");
        text.className = "typing-text";
        text.textContent = "Escribiendo...";
        typing.appendChild(text);

        messagesBox.appendChild(typing);
        scrollToBottom();
    }

    /** Elimina el indicador de escritura si existe. */
    function hideTyping() {
        const typing = document.getElementById("typing-indicator");
        if (typing) {
            typing.remove();
        }
    }

    /** Hace scroll automático al final del área de mensajes. */
    function scrollToBottom() {
        messagesBox.scrollTop = messagesBox.scrollHeight;
    }

    /** Bloquea o desbloquea los controles durante la espera. */
    function setWaiting(state) {
        isWaiting = state;
        sendButton.disabled = state;
        messageInput.disabled = state;
        if (!state) {
            messageInput.focus();
        }
    }

    /** Muestra el mensaje de bienvenida del agente activo. */
    function showWelcome() {
        const agent = agents.find(function (item) { return item.key === selectedAgent; });
        if (!agent) return;
        messagesBox.innerHTML = "";
        chatTitle.textContent = "Nueva conversación";
        addMessage(
            "Hola, soy el asistente de " + agent.display_name +
            ". ¿En qué puedo ayudarte?",
            "agent",
            agent.display_name
        );
    }

    // -----------------------------------------------------------------
    // Selección de agente
    // -----------------------------------------------------------------
    async function selectAgent(agentKey) {
        selectedAgent = agentKey;
        activeConversationId = null;

        // Actualiza el estado visual de las tarjetas
        Array.prototype.forEach.call(
            agentList.querySelectorAll(".agent-card"),
            function (card) {
                const isTarget = card.dataset.agent === agentKey;
                card.classList.toggle("is-active", isTarget);
                card.setAttribute("aria-checked", isTarget ? "true" : "false");
            }
        );

        const agent = agents.find(function (item) { return item.key === agentKey; });
        chatAgentName.textContent = agent ? agent.display_name : agentKey;
        await loadConversations(true);
    }

    // -----------------------------------------------------------------
    // Render de la lista de agentes
    // -----------------------------------------------------------------
    function renderAgents() {
        agentList.innerHTML = "";

        if (!agents.length) {
            const empty = document.createElement("p");
            empty.className = "agent-empty";
            empty.textContent = "No hay agentes configurados en app.py.";
            agentList.appendChild(empty);
            selectedAgent = null;
            chatAgentName.textContent = "Sin agente seleccionado";
            messagesBox.innerHTML = "";
            conversationList.innerHTML = "";
            chatTitle.textContent = "Selecciona un agente";
            return;
        }

        agents.forEach(function (agent) {
            const card = document.createElement("button");
            card.type = "button";
            card.className = "agent-card";
            card.setAttribute("role", "radio");
            card.dataset.agent = agent.key;

            const icon = document.createElement("span");
            icon.className = "agent-card-icon";
            icon.textContent = agent.icon || "💬";

            const body = document.createElement("span");
            body.className = "agent-card-body";

            const name = document.createElement("span");
            name.className = "agent-card-name";
            name.textContent = agent.display_name;

            const desc = document.createElement("span");
            desc.className = "agent-card-desc";
            desc.textContent = agent.description || agent.agent_name;

            body.appendChild(name);
            body.appendChild(desc);
            card.appendChild(icon);
            card.appendChild(body);

            card.addEventListener("click", function () {
                if (isWaiting) return;
                selectAgent(agent.key);
            });

            agentList.appendChild(card);
        });

        // Si el agente seleccionado ya no existe, selecciona el primero
        const stillExists = agents.some(function (a) { return a.key === selectedAgent; });
        selectAgent(stillExists ? selectedAgent : agents[0].key);
    }

    // -----------------------------------------------------------------
    // Llamadas a la API
    // -----------------------------------------------------------------
    async function loadAgents() {
        try {
            const response = await fetch(API_BASE + "/api/agents");
            const data = await response.json();
            agents = data.agents || [];
            renderAgents();
        } catch (error) {
            console.error("No se pudo cargar la lista de agentes:", error);
            agentList.innerHTML = "";
            const empty = document.createElement("p");
            empty.className = "agent-empty";
            empty.textContent = "No se pudo cargar la lista de agentes.";
            agentList.appendChild(empty);
        }
    }

    async function loadConversations(openLatest) {
        if (!selectedAgent) return;
        conversationList.innerHTML = "";
        const loading = document.createElement("p");
        loading.className = "agent-empty";
        loading.textContent = "Cargando historial...";
        conversationList.appendChild(loading);

        try {
            const response = await fetch(
                API_BASE + "/api/conversations?agent=" + encodeURIComponent(selectedAgent)
            );
            const data = await response.json();
            if (!response.ok) throw new Error(data.error || "No se pudo cargar el historial.");

            renderConversations(data.conversations || []);
            if (openLatest && data.conversations.length) {
                await openConversation(data.conversations[0].id);
            } else if (openLatest) {
                showWelcome();
                activeConversationId = null;
            }
        } catch (error) {
            conversationList.innerHTML = "";
            const item = document.createElement("p");
            item.className = "agent-empty";
            item.textContent = "No se pudo cargar el historial.";
            conversationList.appendChild(item);
            console.error(error);
        }
    }

    function renderConversations(conversations) {
        conversationList.innerHTML = "";
        if (!conversations.length) {
            const empty = document.createElement("p");
            empty.className = "agent-empty";
            empty.textContent = "Aún no hay conversaciones.";
            conversationList.appendChild(empty);
            return;
        }

        conversations.forEach(function (conversation) {
            const row = document.createElement("div");
            row.className = "conversation-row";
            row.classList.toggle("is-active", conversation.id === activeConversationId);

            const openButton = document.createElement("button");
            openButton.type = "button";
            openButton.className = "conversation-item";
            openButton.textContent = conversation.title;
            openButton.title = conversation.title;
            openButton.addEventListener("click", function () {
                if (!isWaiting) openConversation(conversation.id);
            });

            const deleteButton = document.createElement("button");
            deleteButton.type = "button";
            deleteButton.className = "conversation-delete";
            deleteButton.textContent = "×";
            deleteButton.title = "Eliminar conversación";
            deleteButton.setAttribute("aria-label", "Eliminar " + conversation.title);
            deleteButton.addEventListener("click", function () {
                deleteConversation(conversation.id);
            });

            row.appendChild(openButton);
            row.appendChild(deleteButton);
            conversationList.appendChild(row);
        });
    }

    async function openConversation(conversationId) {
        try {
            const response = await fetch(
                API_BASE + "/api/conversations/" + encodeURIComponent(conversationId)
            );
            const data = await response.json();
            if (!response.ok) throw new Error(data.error || "No se pudo abrir.");

            activeConversationId = data.id;
            chatTitle.textContent = data.title;
            messagesBox.innerHTML = "";
            data.messages.forEach(function (message) {
                addMessage(
                    message.content,
                    message.role === "user" ? "user" : "agent",
                    message.role === "user" ? "Tú" : chatAgentName.textContent
                );
            });
            if (!data.messages.length) showWelcome();
            await loadConversations(false);
            scrollToBottom();
        } catch (error) {
            addMessage("No se pudo abrir esta conversación.", "error");
            console.error(error);
        }
    }

    async function startNewConversation() {
        if (isWaiting || !selectedAgent) return;
        try {
            const response = await fetch(API_BASE + "/api/conversations", {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body: JSON.stringify({ agent: selectedAgent })
            });
            const data = await response.json();
            if (!response.ok) throw new Error(data.error || "No se pudo iniciar.");

            activeConversationId = data.id;
            chatTitle.textContent = data.title;
            showWelcome();
            await loadConversations(false);
            return activeConversationId;
        } catch (error) {
            addMessage("No se pudo iniciar una conversación nueva.", "error");
            console.error(error);
            return null;
        }
    }

    async function deleteConversation(conversationId) {
        if (isWaiting) return;
        if (!window.confirm("¿Eliminar esta conversación del historial?")) return;
        try {
            const response = await fetch(
                API_BASE + "/api/conversations/" + encodeURIComponent(conversationId),
                { method: "DELETE" }
            );
            if (!response.ok) throw new Error("No se pudo eliminar la conversación.");
            if (activeConversationId === conversationId) {
                activeConversationId = null;
                await loadConversations(true);
            } else {
                await loadConversations(false);
            }
        } catch (error) {
            window.alert(error.message);
        }
    }

    async function sendMessage(text) {
        if (!activeConversationId) {
            const newId = await startNewConversation();
            if (!newId) return;
        }
        addMessage(text, "user", "Tú");
        setWaiting(true);
        showTyping();

        try {
            const response = await fetch(API_BASE + "/api/chat", {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body: JSON.stringify({
                    agent: selectedAgent,
                    message: text,
                    conversation_id: activeConversationId
                })
            });

            const data = await response.json();
            hideTyping();

            if (!response.ok) {
                addMessage(data.error || "Ocurrió un error inesperado.", "error");
                return;
            }

            addMessage(data.reply, "agent", chatAgentName.textContent);
            chatTitle.textContent = data.title;
            await loadConversations(false);
        } catch (error) {
            hideTyping();
            addMessage(
                "No se pudo conectar con el servidor. Verifica que el backend esté en ejecución.",
                "error"
            );
            console.error("Error en la solicitud:", error);
        } finally {
            setWaiting(false);
        }
    }

    // -----------------------------------------------------------------
    // Eventos
    // -----------------------------------------------------------------
    chatForm.addEventListener("submit", function (event) {
        event.preventDefault();
        if (isWaiting || !selectedAgent) return;

        const text = messageInput.value.trim();
        if (!text) return;

        messageInput.value = "";
        sendMessage(text);
    });

    newConversationBtn.addEventListener("click", function () {
        startNewConversation();
    });

    // -----------------------------------------------------------------
    // Inicialización
    // -----------------------------------------------------------------
    (function init() {
        loadAgents();
        messageInput.focus();
    })();

})();
