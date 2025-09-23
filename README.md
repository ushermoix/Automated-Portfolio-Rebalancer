# 🔄 Automated Portfolio Rebalancer

> A smart contract that automatically rebalances crypto portfolios to maintain target allocations 📊

## 🚀 Overview

The Automated Portfolio Rebalancer is a Clarity smart contract that helps users maintain their desired asset allocation by automatically rebalancing their portfolios when token percentages drift from target allocations.

## ✨ Features

- 📈 **Portfolio Management**: Create and manage multiple portfolios
- 🎯 **Target Allocation**: Set target percentages for each token
- ⚖️ **Auto Rebalancing**: Automatically rebalance when thresholds are exceeded  
- 💰 **Multi-Token Support**: Support for STX, BTC, ETH, and USDC
- 🔒 **Access Control**: Owner-only administrative functions
- 📊 **Real-time Tracking**: Monitor portfolio values and allocations

## 🛠️ Core Functions

### Portfolio Operations
- `create-portfolio` - Create a new portfolio
- `set-target-allocation` - Set target percentage for tokens
- `deposit-token` - Add tokens to portfolio
- `withdraw-token` - Remove tokens from portfolio
- `rebalance-portfolio` - Manually trigger rebalancing

### Administrative
- `add-supported-token` - Add new supported tokens
- `update-token-price` - Update token prices
- `set-rebalance-threshold` - Set rebalancing sensitivity
- `auto-rebalance-all` - Rebalance all active portfolios

### Read-Only Functions
- `get-portfolio` - Get portfolio details
- `get-portfolio-holding` - Get specific token holdings
- `get-user-portfolios` - Get user's portfolio list
- `check-rebalance-needed` - Check if rebalancing is needed

## 🎮 Usage Examples

### Creating a Portfolio
```clarity
(contract-call? .automated-portfolio-rebalancer create-portfolio "My Crypto Portfolio")
```

### Setting Target Allocations
```clarity
(contract-call? .automated-portfolio-rebalancer set-target-allocation u1 "STX" u4000)  ;; 40%
(contract-call? .automated-portfolio-rebalancer set-target-allocation u1 "BTC" u3000)  ;; 30%
(contract-call? .automated-portfolio-rebalancer set-target-allocation u1 "ETH" u2000)  ;; 20%
(contract-call? .automated-portfolio-rebalancer set-target-allocation u1 "USDC" u1000) ;; 10%
```

### Depositing Tokens
```clarity
(contract-call? .automated-portfolio-rebalancer deposit-token u1 "STX" u1000)
(contract-call? .automated-portfolio-rebalancer deposit-token u1 "BTC" u50)
```

### Manual Rebalancing
```clarity
(contract-call? .automated-portfolio-rebalancer rebalance-portfolio u1)
```

## 🔧 Configuration

### Default Settings
- **Rebalance Threshold**: 5% (500 basis points)
- **Platform Fee**: 1% (100 basis points)
- **Supported Tokens**: STX, BTC, ETH, USDC

### Adjusting Threshold
```clarity
(contract-call? .automated-portfolio-rebalancer set-rebalance-threshold u300) ;; 3%
```

## 📋 Error Codes

| Code | Description |
|------|-------------|
| u100 | Owner only function |
| u101 | Resource not found |
| u102 | Insufficient balance |
| u103 | Invalid amount |
| u104 | Invalid percentage |
| u105 | Portfolio not found |
| u106 | Token not supported |
| u107 | Rebalance not needed |
| u108 | Unauthorized access |

## 🚀 Getting Started

1. **Deploy Contract**: Deploy to Stacks network
2. **Initialize Tokens**: Add supported tokens and set prices
3. **Create Portfolio**: Create your first portfolio
4. **Set Targets**: Define your desired allocation
5. **Deposit Funds**: Add tokens to your portfolio
6. **Auto-Rebalance**: Let the contract maintain your allocation

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

## 📦 Deployment

Deploy to testnet:
```bash
clarinet deploy --testnet
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## 📄 License

MIT License - see LICENSE file for details

## 🔗 Links

- [Clarity Documentation](https://docs.stacks.co/clarity)
- [Clarinet Documentation](https://github.com/hirosystems/clarinet)
- [Stacks Blockchain](https://www.stacks.co/)

---

*Built with ❤️ for automated DeFi strategies*
