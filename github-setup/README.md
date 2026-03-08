# xNFTrek — OpenClaw Agent Team

A 7-agent AI team built on [OpenClaw](https://openclaw.com), designed to communicate, collaborate, and operate through WhatsApp and Discord.

## The Team

| Agent | Role |
|-------|------|
| **Spike** | Captain — team lead and coordinator |
| **Gamalt** | Lore keeper and strategist |
| **Menora** | Spiritual guide and mediator |
| **Nerea** | Explorer and scout |
| **Ragna** | Warrior and security specialist |
| **Senith** | Engineer and builder |
| **Theela** | Diplomat and communicator |

## Project Structure

```
├── souls/              # Agent identity & personality definitions
│   ├── spike/          # Each agent has IDENTITY.md + SOUL.md
│   ├── gamalt/
│   ├── menora/
│   ├── nerea/
│   ├── ragna/
│   ├── senith/
│   ├── theela/
│   └── shared/         # Shared context (USER.md)
├── scripts/            # Automation & setup scripts
├── docs/               # Project documentation
├── dashboards/         # HTML dashboards & UI
└── assets/             # Character portraits & images
```

## Getting Started

See [docs/starthere.md](docs/starthere.md) for full setup instructions.

## Infrastructure

- **Gateway**: OpenClaw running on Ubuntu Linux
- **Channels**: WhatsApp (primary), Discord (planned)
- **AI Models**: Multi-provider setup via OpenClaw

## License

MIT
