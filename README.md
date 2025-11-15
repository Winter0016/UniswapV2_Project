# UniswapV2 + Upgraded DSCEngine Integration

This project integrates a UniswapV2-style decentralized exchange with an **upgraded DSCEngine stablecoin system**, introducing **zap functions** for simplified liquidity operations and secure role-based access for stablecoin management.

---

## Features

### UniswapV2 Enhancements
- **AddZap Liquidity**: Users can add liquidity using **a single token**. The contract automatically converts and pairs it with the required token(s). Supported inputs:
  - Stablecoin from DSCEngine
  - WETH and WBTC from trusted contracts  

  **Enhanced precision**: The addZap logic minimizes **integer truncation loss** when converting between tokens, improving the efficiency of liquidity provision.

- **RemoveZap Liquidity**: Users can withdraw liquidity in the **form of a single token** (stablecoin, WETH, or WBTC) instead of receiving both tokens in the pair.  
  **Reduced truncation loss**: The removeZap logic ensures more accurate token returns compared to regular remove liquidity.

---

### DSCEngine Upgrades
DSCEngine is an **Exogenous, Decentralized, Anchored, Crypto-Collateralized stablecoin system** backed by WETH and WBTC, with the following features:

- **Stablecoin Properties**:
  - Pegged 1:1 to USD
  - Algorithmically stable
  - Minimalistic design (like DAI but without governance or fees)

- **Core Functions**:
  - `depositCollateral` / `redeemCollateral`
  - `mintDsc` / `burnDsc`
  - `depositCollateralOnUserBehalf` / `mintDscOnUserBehalf`
  - `burnDscAndRedeemCollateralOnUserBehalf`
  - `exclusive_Transfer_StableCoin_For_Mint_Burn_Redeem_Role` – enables UniswapV2 to take stablecoin from users directly for zap operations without individual approvals (users only approve WETH/WBTC).
  - `liquidate` – allows third parties to pay off undercollateralized users’ DSC debt and claim their collateral plus a liquidation bonus. Ensures system stability and enforces health factor rules.

- **Admin Management**: The `deployDSC` contract is the admin, ensuring **no individual wallet holds administrative privileges**.

---

### Access Control
- **MINT_BURN_REDEEM_ROLE**: Grants UniswapV2 authority to perform stablecoin operations on behalf of users during liquidity operations.  
- **Secure Role-Based Operations**: Only addresses or contracts with the proper role can perform sensitive operations.

---

### How It Works

1. **Deploy DSCEngine**: Backed by WETH/WBTC, pegged to $1 USD.
2. **Assign Roles**: UniswapV2 is granted `MINT_BURN_REDEEM_ROLE` to interact with DSCEngine securely.
3. **Zap Functions**:
   - `addZap`: Users provide a single token; UniswapV2 converts it and adds liquidity automatically.  
     - Stablecoin is taken via `exclusive_Transfer_StableCoin_For_Mint_Burn_Redeem_Role`.
     - WETH/WBTC require user approval.
   - `removeZap`: Users can withdraw liquidity in a single token form, minimizing truncation loss.
4. **Stablecoin Operations**: With the proper role, UniswapV2 can call `mint`, `burn`, `redeemOnBehalf`, and `exclusive_Transfer_StableCoin_For_Mint_Burn_Redeem_Role` for seamless liquidity operations.
5. **Liquidation**: Undercollateralized users can be liquidated via the `liquidate` function, ensuring system solvency and rewarding liquidators.

---

### Testing & Security
- All functions, including `depositCollateral`, `mintDsc`, `burnDsc`, `redeemCollateral`, `liquidate`, and `exclusive_Transfer_StableCoin_For_Mint_BURN_REDEEM_Role`, have been **manually unit tested** to ensure proper functionality and security.
- AddZap/removeZap logic has been **optimized to reduce integer truncation errors**, improving user token returns during liquidity operations.

---

### Usage Examples

```solidity
// Add liquidity using only stablecoin
uniswapV2.addZap(stablecoin, amount, minLiquidity);

// Remove liquidity in WETH
uniswapV2.removeZap(tokenPair, liquidityAmount, desiredToken, recipient);

// Liquidate an undercollateralized user
dscEngine.liquidate(collateralToken, targetUser);
```

### Token Approvals & Zap Precision

- **Stablecoin approvals** are **not required** thanks to `exclusive_Transfer_StableCoin_For_Mint_BURN_REDEEM_Role`.
- **WETH and WBTC** must be approved by the user before zap operations.
- **Zap operations** reduce **rounding/truncation loss**, ensuring more precise token conversions during add/remove liquidity.

---

### Security & Governance

- **Decentralized Administration**: Only the `deployDSC` contract holds admin privileges, preventing any single wallet from controlling the system.
- **Role-Based Security**: Sensitive operations, such as minting, burning, and redeeming stablecoin on behalf of users, require the `MINT_BURN_REDEEM_ROLE`.
- **User-Friendly**: Zap functions simplify liquidity management while retaining full security for stablecoin operations.
