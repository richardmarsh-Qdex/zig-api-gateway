# High-Performance API Gateway - Zig

A high-performance API gateway built with Zig.

## Features

- HTTP request routing
- Request proxying
- Health check endpoint
- Middleware support
- High performance and low latency

## Installation

```bash
zig build
```

## Running

```bash
zig build run
```

The server will listen on `http://127.0.0.1:3000`

## API Endpoints

- GET / - Root endpoint
- GET /api/health - Health check
- POST /api/proxy - Proxy request

## Tech Stack

- Zig
- Standard Library HTTP
