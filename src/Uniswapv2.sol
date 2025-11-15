// SPDX-License-Identifier: MIT

pragma solidity ^0.8.24;
import {Ownable} from "openzeppelin-contracts/contracts/access/Ownable.sol";
import {IUniswapV2Router01} from "v2-periphery/interfaces/IUniswapV2Router01.sol";
import {IUniswapV2Factory} from "v2-core/interfaces/IUniswapV2Factory.sol";
import {IUniswapV2Pair} from "v2-core/interfaces/IUniswapV2Pair.sol";
import {IERC20} from "openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";
import {PriceConverter} from "./PriceConverter.sol";
import {AggregatorV3Interface} from "chainlink-brownie-contracts/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
import {IDSCEngine} from "../interfaces/IDSCEngine.sol";
import {console2} from "forge-std/console2.sol";
import {FullMath} from "v3-core/contracts/libraries/FullMath.sol";
import {UniswapV2Library} from "v2-periphery/libraries/UniswapV2Library.sol";
import {ReentrancyGuard} from "openzeppelin-contracts/contracts/utils/ReentrancyGuard.sol";

contract Uniswapv2 is Ownable,ReentrancyGuard{
    
    error Uniswapv2_InvalidTokenAddress();
    error Uniswapv2_WeDontHaveEnoughFundsForYouToBorrow(uint256 funds,uint256 amounttoborrow );
    error Uniswapv2_Please_Approve_This_Contract_With_Amount_You_Borrowed(uint256 amount);
    error Uniswapv2_Please_Aprrove_This_Contract_With_Token_And_Amount_You_Want_To_Add(address token,uint256 amount);
    error Uniswapv2_EthWithDraw_Different_EthToLiquidate(uint256 withdraw, uint256 ethliquidate,uint256 ethtoliquidate,uint k);
    error Uniswap2_new_K_Is_Not_Good(string k,uint256 left,uint256 right,uint256 y);
    error Uniswapv2_Y_Is_Incorrect(uint256 y,uint256 stablecoin, uint256 total);
    error Uniswapv2_MoreThanZero();

    event Uniswapv2_LeftOverBalanceToken(uint256 a,uint256 b);
    event Uniswapv2_LeftOverBalanceCoin(uint256 a,uint256 b);
    event Uniswapv2_AddLiquidity(uint256 A ,uint256 B,uint256 C , uint256 D);
    event Uniswapv2_RemoveLiquidity(uint256 A,uint256 B,uint256 C);
    event Uniswapv2_RemoveLiquidityStablecoin();
    error Uniswapv2_CheckingMath(uint256 AmountEthWithdraw,uint256 revertConvertToCoinForChecking ,uint256 AmountStableCoinToAddLiquidate);
    address public immutable factory;
    address public immutable router;
    address[] private isAllowedtoken; //order should be weth,btc when deployed
    address StableCoinEngine;
    mapping (address token => address priceFeed) private s_priceFeeds; //order should be weth,btc as well

    // struct BorrowStruct{
    //     uint256 depositamount;
    //     address tokendeposit;
    //     uint256 borrowamount;
    //     address tokenborrow;
    // }
    // mapping(address => BorrowStruct ) private UserBorrowAmount;
    struct ZapAddLiquidity{
        mapping(address => uint256 )token;
        mapping(address  => uint256 ) deposit;
        mapping(address => uint256 ) mint;
    }
    mapping(address => ZapAddLiquidity) private UserZap;
    using PriceConverter for uint256;

    uint256 constant LOCK_DURATION = 86400; //24 hours
    uint256 constant LIQUIDATE_THRESHOLD = 50; //check note2 about the explanation of liquidate!
    uint256 constant LIQUIDATE_PRECISION = 100;

    constructor(address _factory ,address _router,address[] memory tokenAddress,address[] memory priceFeedAddress,address _StableCoinEngine) Ownable(msg.sender){

        factory = _factory;
        router = _router;
        StableCoinEngine = _StableCoinEngine;
        for(uint i = 0 ; i < tokenAddress.length ; i++){
            s_priceFeeds[tokenAddress[i]] = priceFeedAddress[i];
            isAllowedtoken.push(tokenAddress[i]);
        }
        
    }

    modifier Validtokenaddress(address tokenA, address tokenB){
        if(tokenA != isAllowedtoken[0] && tokenA != isAllowedtoken[1] && tokenA != isAllowedtoken[2]){
            revert Uniswapv2_InvalidTokenAddress();
        }
        if(tokenB != isAllowedtoken[0] && tokenB != isAllowedtoken[1] && tokenB != isAllowedtoken[2]){
            revert Uniswapv2_InvalidTokenAddress();
        }
        _;
    }
    modifier MoreThanZero(uint256 amount){
        if(amount <= 0){
            revert Uniswapv2_MoreThanZero();
        }
        _;
    }


    function addLiquidity (address tokenA,address tokenB , uint256 amountTokenA , uint256 amountTokenB,uint256 amountTokenAMinOptional,uint256 amountTokenBMinOptional) Validtokenaddress(tokenA,tokenB) nonReentrant() MoreThanZero(amountTokenA) MoreThanZero(amountTokenB) public returns(uint liquidity) {
        (address tokenaddress , address stablecoinaddress ) = tokenA == isAllowedtoken[0] || tokenA == isAllowedtoken[1] ? (tokenA,tokenB) : (tokenB,tokenA);
        IERC20(tokenaddress).transferFrom(msg.sender, address(this), tokenaddress == tokenA ? amountTokenA : amountTokenB );
        IDSCEngine(StableCoinEngine).exclusive_Transfer_StableCoin_For_Mint_Burn_Redeem_Role(msg.sender, stablecoinaddress == tokenA ? amountTokenA : amountTokenB);
        // IERC20(tokenB).transferFrom(msg.sender, address(this), amountTokenB); added exclusive_transfering;
        IERC20(tokenA).approve(router, amountTokenA);   
        IERC20(tokenB).approve(router,amountTokenB);
        (,,liquidity) = IUniswapV2Router01(router).addLiquidity(tokenA, tokenB, amountTokenA, amountTokenB, amountTokenAMinOptional , amountTokenBMinOptional, msg.sender, block.timestamp);
    }


    function removeLiquidity (
        address tokenA,
        address tokenB,
        uint liquidity,
        uint amountAMin,
        uint amountBMin
        ) Validtokenaddress(tokenA,tokenB) nonReentrant() public returns (uint amountA, uint amountB){
            address pair = IUniswapV2Factory(factory).getPair(tokenA, tokenB);
            IERC20(pair).transferFrom(msg.sender, address(this), liquidity);
            IERC20(pair).approve(router, liquidity);
            (amountA,amountB) = IUniswapV2Router01(router).removeLiquidity(tokenA, tokenB, liquidity, amountAMin, amountBMin, msg.sender, block.timestamp);
    }

    function zapRemoveLiquidity(address tokenA,address tokenB,uint256 liquidity,uint amountAMin,uint amountBMin) public nonReentrant() MoreThanZero(liquidity) returns(uint256,uint256){
        address pair = UniswapV2Library.pairFor(factory, tokenA, tokenB); // dont cost gas => gas efficient
        require(pair != address(0), "Get lost bitch");
        address tokenwethorbtc = tokenA == isAllowedtoken[0] || tokenA == isAllowedtoken[1] ? tokenA : tokenB;
        address tokencoin = tokenA == isAllowedtoken[0] || tokenA == isAllowedtoken[1] ? tokenB : tokenA;
        IERC20(pair).transferFrom(msg.sender, address(this), liquidity);
        IERC20(pair).approve(router, liquidity);
        (uint256 amountA, uint256 amountB) = IUniswapV2Router01(router).removeLiquidity(tokenA, tokenB, liquidity, amountAMin, amountBMin, msg.sender, block.timestamp);
        if(UserZap[msg.sender].token[tokenwethorbtc] > 0){
            uint256 amountWethReceive = tokenwethorbtc == tokenA ? amountA: amountB;
            uint256 amountToBurn = tokenwethorbtc == tokenA ? amountB : amountA;
            uint256 amountCoinLoseDueTruncation = 0 ;
            uint256 amountToRedeemCollateral = 0;
            if(IERC20(pair).balanceOf(msg.sender) == 0){
                amountCoinLoseDueTruncation = UserZap[msg.sender].mint[tokencoin] - amountToBurn; 
                amountToRedeemCollateral = UserZap[msg.sender].deposit[tokenwethorbtc];
            }else{
                AggregatorV3Interface priceFeed = AggregatorV3Interface(s_priceFeeds[tokenwethorbtc]);

                uint256 r =  (PriceConverter.getPrice(priceFeed));
                amountToRedeemCollateral = (amountToBurn * 1e18)/r;
            }
            
            UserZap[msg.sender].deposit[tokenwethorbtc] -= amountToRedeemCollateral;
            UserZap[msg.sender].mint[tokencoin] -= amountToBurn + amountCoinLoseDueTruncation;

            emit Uniswapv2_RemoveLiquidity(amountToBurn,amountWethReceive,amountToRedeemCollateral);
            IDSCEngine(StableCoinEngine).burnDscAndRedeemCollateralOnUserBehalf(msg.sender, amountToBurn,amountCoinLoseDueTruncation ,amountToRedeemCollateral,tokenwethorbtc);
        }else{
            uint256 amountCoinAfterRemove = tokencoin == tokenA ? amountA : amountB;
            uint256 amountEthToConvert = tokenwethorbtc == tokenA ? amountA : amountB;
            IERC20(tokenwethorbtc).transferFrom(msg.sender, address(this), amountEthToConvert);
            IERC20(tokenwethorbtc).approve(StableCoinEngine, amountEthToConvert);
            uint256 amountToMint = IDSCEngine(StableCoinEngine).GiveBackStableCoinFromWeth(msg.sender, amountEthToConvert, tokenwethorbtc);
            emit Uniswapv2_RemoveLiquidityStablecoin();
            emit Uniswapv2_RemoveLiquidity(amountEthToConvert,amountToMint,amountCoinAfterRemove);
            UserZap[msg.sender].deposit[tokenwethorbtc] -= amountEthToConvert;
            UserZap[msg.sender].mint[tokenwethorbtc] -= amountEthToConvert;
        }
        return(amountA,amountB);
    }

    function previewZapAdd(
        address tokenA,
        address tokenB,
        address inputToken,
        uint256 amountIn
    ) external view Validtokenaddress(tokenA, tokenB) returns (uint256, uint256, uint256) {
        address pair = UniswapV2Library.pairFor(factory, tokenA, tokenB);
        (address t0, address t1) = UniswapV2Library.sortTokens(tokenA, tokenB);
        (uint256 r0, uint256 r1, ) = IUniswapV2Pair(pair).getReserves();

        // identify stablecoin side
        address stablecoin = isAllowedtoken[2];
        bool isStableToken0 = (t0 == stablecoin);
        uint256 reserveStable = isStableToken0 ? r0 : r1;
        uint256 reserveOther = isStableToken0 ? r1 : r0;
        address otherToken = isStableToken0 ? t1 : t0;

        // if inputToken is the collateral (otherToken) or stablecoin
        if (inputToken == otherToken) {
            // user supplies collateral token (e.g. WETH). We'll mint stablecoin from some portion.
            AggregatorV3Interface priceFeed = AggregatorV3Interface(s_priceFeeds[otherToken]);

            uint256 r =  (PriceConverter.getPrice(priceFeed)); // assume already scaled to 1e18
            // replicate your formula carefully (use FullMath for scaled mul/div)
            // simplified approach: compute y according to your earlier derived equation:
            // num = reserveStable * amountIn
            // den = reserveOther + (reserveStable / price)
            // y = num / den  (scaled with 1e18)
            uint256 num = FullMath.mulDiv(reserveStable, amountIn, 1); // no extra scaling in numerator
            // den scaled: reserveOther + (reserveStable * 1e18 / r)
            uint256 denomScaled = reserveOther + FullMath.mulDiv(reserveStable, 1e18, r);
            uint256 y = FullMath.mulDiv(num, 1e18, denomScaled) / 1e18; // y in stablecoin units
            uint256 stableToAdd = amountIn - y;
            uint256 ethToAdd = FullMath.mulDiv(y, 1e18, r); // convert y back to collateral units
            return (stableToAdd, ethToAdd, y);
        } else if (inputToken == stablecoin) {
            // user supplies stablecoin -> convert some to other token
            AggregatorV3Interface priceFeed = AggregatorV3Interface(s_priceFeeds[otherToken]);
            uint256 r =  (PriceConverter.getPrice(priceFeed)); // assume already scaled to 1e18
            uint256 num = FullMath.mulDiv(reserveOther, amountIn, 1);
            uint256 denomScaled = reserveOther + FullMath.mulDiv(reserveStable, 1e18, r);
            uint256 y = FullMath.mulDiv(num, 1e18, denomScaled) / 1e18;
            uint256 collateralToAdd = FullMath.mulDiv(y, 1e18, r);
            uint256 stableToAdd = amountIn - y;
            return (stableToAdd, collateralToAdd, y);
        } else {
            revert Uniswapv2_InvalidTokenAddress();
        }
    }

    function zapAddLiquidity(address tokenA,address tokenB,address tokenadd,uint256 amount,uint256 amountTokenAMinOptional,uint256 amountTokenBMinOptional) Validtokenaddress(tokenA,tokenB) nonReentrant() MoreThanZero(amount) public returns(uint,uint256,uint256,uint256){
        address pair = UniswapV2Library.pairFor(factory, tokenA, tokenB); // dont cost gas => gas efficient
        if (pair.code.length == 0) {
            pair = IUniswapV2Factory(factory).createPair(tokenA, tokenB); // only call if it truly doesn't exist
        }
        // address pairtoken0 = IUniswapV2Pair(pair).token0(); // user may enter different order token so we will just use this one.
        // address pairtoken1 = IUniswapV2Pair(pair).token1(); // an extra blockchain external calls => cost gas !

        (address pairtoken0, address pairtoken1) = UniswapV2Library.sortTokens(tokenA, tokenB); //library dont cost gas or any math execution.

        (uint256 reserve0 , uint256 reserve1, ) = IUniswapV2Pair(pair).getReserves();

        // Determine which is stablecoin and which is other token
        address stablecoinaddress = pairtoken0 == isAllowedtoken[2] ? pairtoken0 : pairtoken1; 

        address othertokenaddress = pairtoken0 == isAllowedtoken[2] ? pairtoken1 : pairtoken0;

        uint256 reservetoken = pairtoken0 == isAllowedtoken[0] || pairtoken0 == isAllowedtoken[1] ? reserve0 : reserve1;

        uint256 reservestablecoin = pairtoken0 == isAllowedtoken[2] ? reserve0 : reserve1;

        uint k;

        uint k2;

        uint256 y;

        uint256 AmountEthToAddLiquidate;

        uint256 AmountStableCoinToAddLiquidate;

        if(tokenadd == isAllowedtoken[0] || tokenadd == isAllowedtoken[1]){
            AggregatorV3Interface priceFeed = AggregatorV3Interface(s_priceFeeds[tokenadd]);

            uint256 r =  (PriceConverter.getPrice(priceFeed));
            uint256 num = reservestablecoin * amount * LIQUIDATE_PRECISION;
            uint256 den = LIQUIDATE_PRECISION * reservestablecoin + (reservetoken * r * LIQUIDATE_THRESHOLD/1e18);

            // boost scale 1e18 more
            y = FullMath.mulDiv(num, 1e18, den);
            y = y / 1e18; // back to 18-decimals

            AmountStableCoinToAddLiquidate = (y*r * LIQUIDATE_THRESHOLD) / (LIQUIDATE_PRECISION*1e18);

            AmountEthToAddLiquidate = amount-y;

            uint256 AmountEthToDepositToMintStableCoin = y;
            if(reservestablecoin > reservetoken){
                k = reservestablecoin / reservetoken;
                k2 = AmountStableCoinToAddLiquidate/AmountEthToAddLiquidate;
            }else{
                k = reservetoken / reservestablecoin;
                k2 = AmountEthToAddLiquidate / AmountStableCoinToAddLiquidate;
            }

            if(k2 < k ){
                revert Uniswap2_new_K_Is_Not_Good("k2 < k",k2,k,y);
            }
            if(k2 - k > 1e18){
                revert Uniswap2_new_K_Is_Not_Good("k2 - k < 1e18",k2,k,y);
            }

            bool success = IERC20(tokenadd).transferFrom(msg.sender, address(this), AmountEthToDepositToMintStableCoin + AmountEthToAddLiquidate);
            if(!success){
                revert Uniswapv2_Please_Aprrove_This_Contract_With_Token_And_Amount_You_Want_To_Add(tokenadd,amount);
            }
            IERC20(tokenadd).approve(StableCoinEngine, AmountEthToDepositToMintStableCoin);
            IDSCEngine(StableCoinEngine).depositAndMintDscOnUserBehalf(msg.sender, AmountEthToDepositToMintStableCoin,AmountStableCoinToAddLiquidate,tokenadd);

            IDSCEngine(StableCoinEngine).exclusive_Transfer_StableCoin_For_Mint_Burn_Redeem_Role(msg.sender, AmountStableCoinToAddLiquidate);
            // IERC20(stablecoinaddress).transferFrom(msg.sender, address(this), AmountStableCoinToAddLiquidate); //added exculsive_transfer

            IERC20(tokenadd).approve(router, AmountEthToAddLiquidate);   
            IERC20(stablecoinaddress).approve(router,AmountStableCoinToAddLiquidate);
            
            (uint256 amountA,uint256 amountB,uint liquidity) = IUniswapV2Router01(router).addLiquidity(othertokenaddress, stablecoinaddress,AmountEthToAddLiquidate,AmountStableCoinToAddLiquidate, amountTokenAMinOptional , amountTokenBMinOptional, msg.sender, block.timestamp); 
            emit Uniswapv2_AddLiquidity(amountA,amountB,AmountEthToAddLiquidate,AmountStableCoinToAddLiquidate);
            UserZap[msg.sender].token[tokenadd] += amount;
            UserZap[msg.sender].deposit[tokenadd] += AmountEthToDepositToMintStableCoin;
            UserZap[msg.sender].mint[stablecoinaddress] += AmountStableCoinToAddLiquidate;        
            if(IERC20(othertokenaddress).balanceOf(address(this)) > 0){
                IERC20(othertokenaddress).transfer(msg.sender,IERC20(othertokenaddress).balanceOf(address(this)));
                emit Uniswapv2_LeftOverBalanceToken(amountA,IERC20(othertokenaddress).balanceOf(address(this)));
            }
            if(IERC20(stablecoinaddress).balanceOf(address(this)) > 0){
                IERC20(stablecoinaddress).transfer(msg.sender,IERC20(stablecoinaddress).balanceOf(address(this)));
                uint256 balanceToBurn = IERC20(stablecoinaddress).balanceOf(address(this));
                IDSCEngine(StableCoinEngine).burnDscOnUserBehalf(msg.sender,balanceToBurn,0 ,othertokenaddress);
                emit Uniswapv2_LeftOverBalanceCoin(amountB,AmountStableCoinToAddLiquidate);
            }
            return (liquidity,AmountEthToAddLiquidate,AmountEthToDepositToMintStableCoin,AmountStableCoinToAddLiquidate );

        }else{
            AggregatorV3Interface priceFeed = AggregatorV3Interface(s_priceFeeds[othertokenaddress]);

            uint256 r =  (PriceConverter.getPrice(priceFeed));

            uint256 num = reservetoken * amount;
            uint256 den = reservetoken + ((reservestablecoin*1e18)/r);

            y = FullMath.mulDiv(num, 1e18, den) / 1e18;



            AmountEthToAddLiquidate = FullMath.mulDiv(y, 1e18, r); // y * 1e18 / r; 

            AmountStableCoinToAddLiquidate = amount - y;

            if((y + AmountStableCoinToAddLiquidate) != amount){
                revert Uniswapv2_Y_Is_Incorrect(y,AmountStableCoinToAddLiquidate,amount);
            }

            if(reservestablecoin > reservetoken){
                k = reservestablecoin / reservetoken;
                k2 = AmountStableCoinToAddLiquidate/AmountEthToAddLiquidate;
            }else{
                k = reservetoken / reservestablecoin;
                k2 = AmountEthToAddLiquidate / AmountStableCoinToAddLiquidate;
            }

            if(k2 < k ){
                revert Uniswap2_new_K_Is_Not_Good("k2 < k",k2,k,y);
            }
            
            if(k2 - k > 1e18){
                revert Uniswap2_new_K_Is_Not_Good("k2 - k < 1e18",k2,k,y);
            }

            IDSCEngine(StableCoinEngine).exclusive_Transfer_StableCoin_For_Mint_Burn_Redeem_Role(msg.sender, amount);
            // bool success = IERC20(tokenadd).transferFrom(msg.sender, address(this), amount); already added exclusive_transfering 

            // if(!success){
            //     revert Uniswapv2_Please_Aprrove_This_Contract_With_Token_And_Amount_You_Want_To_Add(tokenadd,amount);
            // }
            
            uint256 AmountEthWithdraw = IDSCEngine(StableCoinEngine).withdrawWethorBtcFromCoin(y, othertokenaddress);

            if(AmountEthWithdraw != AmountEthToAddLiquidate ){
                revert Uniswapv2_EthWithDraw_Different_EthToLiquidate(AmountEthWithdraw,AmountEthToAddLiquidate,AmountStableCoinToAddLiquidate,k);
            }
            uint256 revertConvertToCoinForChecking = FullMath.mulDiv(AmountEthWithdraw, r, 1e18);
            uint256 dust = y > revertConvertToCoinForChecking ? y - revertConvertToCoinForChecking : 0;
            AmountStableCoinToAddLiquidate += dust; // compensate the user

            if(AmountStableCoinToAddLiquidate + revertConvertToCoinForChecking != amount ){
                revert Uniswapv2_CheckingMath(AmountStableCoinToAddLiquidate,revertConvertToCoinForChecking,amount);
            }

            IERC20(othertokenaddress).approve(router, AmountEthWithdraw);
            IERC20(stablecoinaddress).approve(router,AmountStableCoinToAddLiquidate);
            (uint256 amountA,uint256 amountB,uint liquidity) = IUniswapV2Router01(router).addLiquidity(stablecoinaddress,othertokenaddress,AmountStableCoinToAddLiquidate,AmountEthWithdraw,amountTokenAMinOptional , amountTokenBMinOptional, msg.sender, block.timestamp); 
            emit Uniswapv2_AddLiquidity(amountA,amountB,AmountStableCoinToAddLiquidate,AmountEthToAddLiquidate);

            if(IERC20(othertokenaddress).balanceOf(address(this)) > 0){
                IERC20(othertokenaddress).transfer(msg.sender,IERC20(othertokenaddress).balanceOf(address(this)));
                emit Uniswapv2_LeftOverBalanceToken(amountA,IERC20(othertokenaddress).balanceOf(address(this)));
            }
            if(IERC20(stablecoinaddress).balanceOf(address(this)) > 0){
                IERC20(stablecoinaddress).transfer(msg.sender,IERC20(stablecoinaddress).balanceOf(address(this)));
                emit Uniswapv2_LeftOverBalanceCoin(amountB,AmountStableCoinToAddLiquidate);
            }
            UserZap[msg.sender].token[tokenadd] += amount;
            UserZap[msg.sender].deposit[othertokenaddress] += AmountEthToAddLiquidate;
            UserZap[msg.sender].mint[othertokenaddress] +=  AmountEthToAddLiquidate;
            return (liquidity,AmountEthToAddLiquidate,0,AmountStableCoinToAddLiquidate ); 
        }

    }
    function LiquidityBalance(address pair) external returns(uint256){
        return IUniswapV2Pair(pair).balance(msg.sender); 
    }
    function returnFactoryAndRouterAddresses() external view returns(address,address){
        return (factory,router);
    }
}