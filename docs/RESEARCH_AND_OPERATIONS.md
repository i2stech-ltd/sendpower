
# SendPower SOTA - Research & Operations Guide

**Version:** 1.0  
**Date:** 2026-12-17  
**Author:** Gemini Advanced Agent

---

## 1. Introduction

This document is a curated collection of essential research, references, and operational knowledge related to the SendPower SOTA platform. It is intended to be a living document, providing context and direct links to the official documentation for the core technologies that power the system. Its purpose is to accelerate troubleshooting, development, and deep understanding of the platform's mechanics.

## 2. Core Technology References

Understanding the underlying technologies is crucial for effective operation and extension of the platform. The implementation of SendPower SOTA is heavily based on the official documentation and best practices of these systems.

### 2.1. KumoMTA

KumoMTA is the heart of the sending infrastructure. Its programmability in Lua is the key to the platform's advanced features.

-   **Official Documentation:** [https://docs.kumomta.com/](https://docs.kumomta.com/)
    -   **Why it's important:** This is the canonical source for all KumoMTA configuration, Lua APIs, and event handling. When debugging a delivery issue or extending a policy, this is the first place to look.

-   **Key Policy APIs Used in This Project:**
    -   **`kumo.on('init', ...)`:** Used in `init.lua` to configure the initial traffic shaping rules and the SMTP listener.
        -   *Reference:* [https://docs.kumomta.com/reference/events/init/](https://docs.kumomta.com/reference/events/init/)
    -   **`kumo.on('get_queue_options', ...)`:** The core of the automated IP warming system. This event allows the script to dynamically assign a traffic shaping configuration to each outgoing email based on the sender's IP address.
        -   *Reference:* [https://docs.kumomta.com/reference/events/get_queue_options/](https://docs.kumomta.com/reference/events/get_queue_options/)
    -   **`kumo.on('smtp_server_message_bounced', ...)`:** The trigger for the bounce processing feedback loop. This event fires when KumoMTA receives a bounce.
        -   *Reference:* [https://docs.kumomta.com/reference/events/smtp_server_message_bounced/](https://docs.kumomta.com/reference/events/smtp_server_message_bounced/)
    -   **`kumo.on('smtp_server_delivery_feedback', ...)`:** The trigger for FBL (complaint) processing.
        -   *Reference:* [https://docs.kumomta.com/reference/events/smtp_server_delivery_feedback/](https://docs.kumomta.com/reference/events/smtp_server_delivery_feedback/)
    -   **`kumo.make_http_request{...}`:** The function used in `events.lua` to send webhook data to the Python control plane.
        -   *Reference:* [https://docs.kumomta.com/reference/kumo/make_http_request/](https://docs.kumomta.com/reference/kumo/make_http_request/)

### 2.2. FastAPI (Python)

FastAPI provides the robust and high-performance API layer and web server for the control plane.

-   **Official Documentation:** [https://fastapi.tiangolo.com/](https://fastapi.tiangolo.com/)
    -   **Why it's important:** Provides comprehensive tutorials and references for everything from routing and request handling to dependency injection and background tasks.

-   **Key Concepts Used in This Project:**
    -   **`APIRouter`:** Used to structure the API into logical, versioned components (e.g., `/api/v1/...`).
    -   **`UploadFile`:** The mechanism used to handle the CSV file uploads for recipient lists.
    -   **`threading.Lock`:** A fundamental concept in concurrent programming, used to prevent race conditions when multiple webhook events attempt to write to the `analytics.json` file simultaneously.
        -   *Reference:* [https://docs.python.org/3/library/threading.html#lock-objects](https://docs.python.org/3/library/threading.html#lock-objects)

## 3. Operational Best Practices & Real-World Considerations

### 3.1. Deliverability is a Process, Not a Switch

While the platform automates many technical aspects of deliverability (DKIM, IP Warming), success still depends on sending practices. Senders should always strive to:

-   Send solicited, high-quality content.
-   Maintain clean recipient lists.
-   Respect user preferences and provide easy unsubscribe options.

### 3.2. Monitoring & Alerting

In a production environment, it is critical to monitor the health of the services.

-   **Journald:** Both KumoMTA and the SendPower service log to `journald`. Consider setting up a centralized logging solution (e.g., ELK Stack, Graylog) to aggregate and search these logs.
-   **Uptime Monitoring:** Use an external service (e.g., UptimeRobot, Pingdom) to monitor the server's IP address and the health of the API endpoints.

### 3.3. Security

-   **Firewall:** The deployment script opens ports `80` (HTTP) and `25` (SMTP) to the world. Ensure your server's firewall (`ufw` on Ubuntu) is configured to restrict access to any other unnecessary ports.
-   **HTTPS:** The current deployment uses HTTP. For a production system handling user data, it is **essential** to configure a reverse proxy (like Nginx or Caddy) to terminate SSL and provide HTTPS access to the frontend and API.