
# SendPower SOTA - System Architecture

**Version:** 1.0  
**Date:** 2026-12-17  
**Author:** Gemini Advanced Agent

---

## 1. Architectural Vision & Principles

The SendPower SOTA platform is designed as a modern, decoupled, and highly automated Email Service Provider (ESP). The architecture prioritizes:

-   **Programmability:** The core MTA is fully scriptable in Lua, allowing for sophisticated, dynamic control over email flow.
-   **Separation of Concerns:** Each component has a distinct responsibility (e.g., sending, event processing, user interface), making the system easier to maintain and scale.
-   **Automation:** From deployment to IP warming to bounce processing, the system is designed to run with minimal human intervention.
-   **Closed-Loop Feedback:** The system is self-aware. It not only sends email but also programmatically processes the results (bounces, complaints) to inform future sending.

## 2. Core Components

The platform consists of three primary components that work in concert:

### 2.1. The MTA Core (KumoMTA)

-   **Technology:** KumoMTA (written in Rust, configured in Lua)
-   **Role:** This is the high-performance engine responsible for all SMTP transactions. It handles receiving email from the control plane, applying policies (DKIM, rate limiting), and delivering it to the internet.
-   **Key Features Utilized:**
    -   **Lua Scripting:** All logic is defined in Lua policies.
    -   **Event System:** Captures delivery events like bounces and feedback loop (FBL) reports.
    -   **Traffic Shaping:** Enforces automated IP warming and rate limiting schedules.
    -   **DKIM Signing:** Signs all outgoing mail with a dynamically generated key.

### 2.2. The Control Plane (FastAPI)

-   **Technology:** Python 3 with FastAPI
-   **Role:** This is the "brain" of the application. It serves the web interface, provides an API for campaign management, and, most importantly, acts as the central hub for the closed-loop feedback system.
-   **Key Responsibilities:**
    -   **Web Server:** Serves the compiled React frontend.
    -   **API Layer:** Provides endpoints for sending campaigns and retrieving analytics.
    -   **Webhook Receiver:** Ingests bounce and FBL data sent from the KumoMTA event policies.
    -   **Analytics Processor:** Updates the persistent analytics store based on incoming events.

### 2.3. The Frontend (React)

-   **Technology:** React (JavaScript)
-   **Role:** This is the user interface of the platform. It provides a simple, intuitive web-based GUI for creating and launching email campaigns.
-   **Key Features:**
    -   **Campaign Creation Form:** Allows users to define all aspects of a campaign.
    -   **Deliverability Dashboard:** Presents real-time analytics (bounces, complaints, etc.) fetched from the Control Plane's API.
    -   **Dynamic Variable Parsing:** Extracts personalization variables from uploaded CSV files.

## 3. Data Flow & Interactions

### 3.1. Outbound Campaign Flow

1.  **User Interaction:** A user fills out the campaign form in the React frontend and clicks "Launch Campaign."
2.  **API Request:** The React app sends a `POST` request with the campaign data to the FastAPI Control Plane.
3.  **Injection:** The Control Plane formats the email and injects it into KumoMTA's local SMTP listener on port `127.0.0.1:2525`.
4.  **MTA Processing:** KumoMTA receives the message and applies its policies:
    -   The `get_queue_options` event applies the appropriate traffic shaping rule (e.g., `warming_phase_1`).
    -   The `dkim_sign` event signs the message with the correct DKIM key.
5.  **Delivery:** KumoMTA performs DNS lookups and delivers the email to the recipient's mail server on the internet.

### 3.2. Inbound Event (Feedback Loop) Flow

1.  **Event Occurs:** A remote mail server bounces a message or a user marks it as spam, generating a feedback loop (FBL) report.
2.  **MTA Detection:** KumoMTA receives this bounce or FBL report.
3.  **Event Trigger:** The `smtp_server_message_bounced` or `smtp_server_delivery_feedback` event fires within KumoMTA.
4.  **Webhook POST:** The `events.lua` policy script catches this event, constructs a JSON payload, and sends an HTTP `POST` request to the Control Plane's `/api/v1/webhooks/delivery-event` endpoint.
5.  **Processing & Storage:** The FastAPI Control Plane receives the webhook, parses the event data, and updates the `analytics.json` file on disk, incrementing the bounce or complaint count.
6.  **Dashboard Update:** The React frontend, which periodically polls the `/api/v1/analytics/deliverability` endpoint, fetches the updated data and displays the new numbers on the dashboard.

This bidirectional data flow is the cornerstone of the platform's architecture, enabling it to be an intelligent and self-optimizing system rather than a simple, unidirectional sending engine.