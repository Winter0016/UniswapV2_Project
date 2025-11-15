// SPDX-License-Identifer :MIT
pragma solidity ^0.8.24;

interface IDSCEngine {
    function depositCollateralOnUserBehalf(address tokenCollateralAddress, uint256 amountCollateral,address use) external;
    function mintDscOnUserBehalf(address user,uint256 amount,address token) external;
    function depositAndMintDscOnUserBehalf(address user,uint256 amountToDeposit,uint256 amountToMint,address toke) external;
    function withdrawWethorBtcFromCoin(uint256 amount,address token) external returns(uint256);
    function PayStableCoinDebtYouMintedWithEthOrCollateralIfExist(address token) external;
    function burnDscOnUserBehalf (address user,uint256 amount,uint256 amountCoinLoseDueTruncation,address token) external;
    function burnDscAndRedeemCollateralOnUserBehalf(address user,uint256 amountToBurn,uint256 amountCoinLoseDueTruncation,uint256 amountToRedeem,address token) external;
    function getValidSafeAmountMintCoinFromCollateral(address collateraltoken, uint256 collateral) external returns(uint256 SafeAmountToMint);
    function exclusive_Transfer_StableCoin_For_Mint_Burn_Redeem_Role(address user,uint256 amount) external;
    function getAccountInformation(address user) external view returns(uint256 totaldscminted,uint256 collateralvalueinusd);
    function GiveBackStableCoinFromWeth(address user,uint256 amountEth,address token) external returns(uint256 amountCoin);
}