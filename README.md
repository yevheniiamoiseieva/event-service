
# Event Service (Forum Management API)


## Overview and Purpose

The Event Service is the **core system** I built to manage all official events, sessions, and lectures for my online forum platform. My primary responsibility with this service is to ensure **data integrity** and reliable control over the event lifecycle. This application is the **Source of Truth**, storing all master data in PostgreSQL.


---

## Caching Strategy: Performance and Consistency

I designed this service to implement two critical patterns that define its relationship with the external Cache Layer (Elasticsearch).

### 1. Write-Through (Guaranteed Cache Synchronization)

This ensures that the Cache Layer always reflects the latest state of the event.
* **Process:** When an event record is successfully committed to PostgreSQL, the code in my Rails model automatically triggers an **asynchronous HTTP request** carrying the updated event data to the external Cache Service.
* **Benefit:** I guarantee that the cache is updated nearly simultaneously with the main database. This minimizes the risk of users receiving stale data.

### 2. Read-Through (Read Optimization)

This is the primary flow for retrieving event details quickly.
* **Process:** The controller logic is configured to prioritize the external Cache Layer.
    * **[Cache HIT]:** If the data is found in the cache, it is immediately returned to the client.
    * **[Cache MISS/Failure]:** If the cache is empty or the Cache Service is unresponsive (a necessary Fail-Safe mechanism), the service safely falls back to querying the **PostgreSQL database**.
* **Benefit:** This significantly reduces the read load on PostgreSQL, as most frequent user requests are served by the high-speed Elasticsearch index.

=======
---

##  Caching Strategy: Performance and Consistency

I designed this service to implement two critical patterns that define its relationship with the external Cache Layer (Elasticsearch).

### 1. Write-Through (Guaranteed Cache Synchronization)

This ensures that the Cache Layer always reflects the latest state of the event.
* **Process:** When an event record is successfully committed to PostgreSQL, the code in my Rails model automatically triggers an **asynchronous HTTP request** carrying the updated event data to the external Cache Service.
* **Benefit:** I guarantee that the cache is updated nearly simultaneously with the main database. This minimizes the risk of users receiving stale data.

### 2. Read-Through (Read Optimization)

This is the primary flow for retrieving event details quickly.
* **Process:** The controller logic is configured to prioritize the external Cache Layer.
    * **[Cache HIT]:** If the data is found in the cache, it is immediately returned to the client.
    * **[Cache MISS/Failure]:** If the cache is empty or the Cache Service is unresponsive (a necessary Fail-Safe mechanism), the service safely falls back to querying the **PostgreSQL database**.
* **Benefit:** This significantly reduces the read load on PostgreSQL, as most frequent user requests are served by the high-speed Elasticsearch index.

---

## Technical Stack

* **Master Data Store:** PostgreSQL
* **Application Environment:** Ruby on Rails API
* **Integration:** I use Faraday for reliable inter-service HTTP communication with the Cache Service.

## Deployment

Both the Event Service and Cache Service are run within a shared Docker Compose network, utilizing Service Discovery for reliable host-to-host communication.
