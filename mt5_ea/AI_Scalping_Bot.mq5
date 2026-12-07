//+------------------------------------------------------------------+
//|                                              AI_Scalping_Bot.mq5 |
//|                                  AI SCALPING BOT — Dafee Bana    |
//|                    XAUUSD AI Hedging Scalping Expert Advisor     |
//+------------------------------------------------------------------+
#property copyright "Dafee Bana – Dafee Cufa"
#property version   "1.00"
#property strict

#include <Trade\Trade.mqh>
#include <Trade\PositionInfo.mqh>

input string InpBackendUrl         = "https://YOUR_BACKEND_HOST/api/mt5/ea"; // Backend EA API Base URL
input string InpEaToken            = "PASTE_YOUR_EA_TOKEN_HERE";             // X-EA-Token from App Settings
input string InpSymbol             = "XAUUSD";                               // Trading Instrument
input double InpLotSize            = 0.01;                                   // Fixed Lot Size (Never Auto-Increased)
input int    InpMaxPositions       = 10;                                     // Max Open Positions (Cap 10)
input bool   InpAllowHedging       = true;                                   // Allow Simultaneous BUY & SELL
input bool   InpAutoTrading        = true;                                   // Enable AI Auto Scalping
input bool   InpUseDynamicAtr      = true;                                   // Use ATR-Based Dynamic SL/TP
input int    InpAtrPeriod          = 14;                                     // ATR Period
input double InpAtrSlMultiplier    = 1.5;                                    // ATR Stop Loss Multiplier
input double InpAtrTpMultiplier    = 2.4;                                    // ATR Take Profit Multiplier
input int    InpFixedSlPoints      = 250;                                    // Fallback Fixed SL (Points)
input int    InpFixedTpPoints      = 400;                                    // Fallback Fixed TP (Points)
input bool   InpUseBreakEven       = true;                                   // Automatic Break-Even
input int    InpBreakEvenPoints    = 150;                                    // Break-Even Trigger (Points)
input bool   InpUseTrailingStop    = true;                                   // Trailing Stop
input int    InpTrailingPoints     = 120;                                    // Trailing Distance (Points)
input int    InpMaxSpreadPoints    = 35;                                     // Spread Filter Max (Points)
input double InpMinAtrVolatility   = 0.35;                                   // Volatility Filter Min ATR ($)
input double InpDailyLossLimit     = 500.0;                                  // Daily Loss Limit ($)
input double InpMaxDrawdownPct     = 10.0;                                   // Max Drawdown (%)
input ulong  InpMagicNumber        = 885599;                                 // EA Magic Number

CTrade        trade;
CPositionInfo posInfo;

int hM1Ema9  = INVALID_HANDLE;
int hM1Ema21 = INVALID_HANDLE;
int hM1Rsi14 = INVALID_HANDLE;
int hM1Atr14 = INVALID_HANDLE;
int hM5Ema9  = INVALID_HANDLE;
int hM5Ema21 = INVALID_HANDLE;
int hM15Ema9 = INVALID_HANDLE;
int hM15Ema21= INVALID_HANDLE;

datetime lastBuyBarTime  = 0;
datetime lastSellBarTime = 0;
double   lastBuyPrice    = 0.0;
double   lastSellPrice   = 0.0;
bool     remoteAutoFlag  = true;
bool     emergencyPaused = false;

//+------------------------------------------------------------------+
//| Initialization                                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   trade.SetExpertMagicNumber(InpMagicNumber);
   remoteAutoFlag = InpAutoTrading;

   hM1Ema9   = iMA(InpSymbol, PERIOD_M1, 9, 0, MODE_EMA, PRICE_CLOSE);
   hM1Ema21  = iMA(InpSymbol, PERIOD_M1, 21, 0, MODE_EMA, PRICE_CLOSE);
   hM1Rsi14  = iRSI(InpSymbol, PERIOD_M1, 14, PRICE_CLOSE);
   hM1Atr14  = iATR(InpSymbol, PERIOD_M1, InpAtrPeriod);
   hM5Ema9   = iMA(InpSymbol, PERIOD_M5, 9, 0, MODE_EMA, PRICE_CLOSE);
   hM5Ema21  = iMA(InpSymbol, PERIOD_M5, 21, 0, MODE_EMA, PRICE_CLOSE);
   hM15Ema9  = iMA(InpSymbol, PERIOD_M15, 9, 0, MODE_EMA, PRICE_CLOSE);
   hM15Ema21 = iMA(InpSymbol, PERIOD_M15, 21, 0, MODE_EMA, PRICE_CLOSE);

   if(hM1Ema9 == INVALID_HANDLE || hM1Atr14 == INVALID_HANDLE || hM5Ema9 == INVALID_HANDLE || hM15Ema9 == INVALID_HANDLE)
   {
      Print("Failed to initialize indicator handles for ", InpSymbol);
      return(INIT_FAILED);
   }

   EventSetTimer(2); // 2-second backend sync & heartbeat
   SendHeartbeat();
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Deinitialization                                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   EventKillTimer();
   IndicatorRelease(hM1Ema9);
   IndicatorRelease(hM1Ema21);
   IndicatorRelease(hM1Rsi14);
   IndicatorRelease(hM1Atr14);
   IndicatorRelease(hM5Ema9);
   IndicatorRelease(hM5Ema21);
   IndicatorRelease(hM15Ema9);
   IndicatorRelease(hM15Ema21);
}

//+------------------------------------------------------------------+
//| Helper: Count Open EA Positions                                  |
//+------------------------------------------------------------------+
int CountOpenPositions(int &buyCount, int &sellCount)
{
   buyCount = 0;
   sellCount = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(posInfo.SelectByIndex(i))
      {
         if(posInfo.Symbol() == InpSymbol && posInfo.Magic() == InpMagicNumber)
         {
            if(posInfo.PositionType() == POSITION_TYPE_BUY) buyCount++;
            else if(posInfo.PositionType() == POSITION_TYPE_SELL) sellCount++;
         }
      }
   }
   return(buyCount + sellCount);
}

//+------------------------------------------------------------------+
//| Helper: Close All EA Positions                                   |
//+------------------------------------------------------------------+
void CloseAllPositions()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(posInfo.SelectByIndex(i))
      {
         if(posInfo.Symbol() == InpSymbol && posInfo.Magic() == InpMagicNumber)
         {
            trade.PositionClose(posInfo.Ticket());
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Helper: Read Single Indicator Value                              |
//+------------------------------------------------------------------+
double GetInd(int handle, int shift)
{
   double buf[];
   ArraySetAsSeries(buf, true);
   if(CopyBuffer(handle, 0, shift, 1, buf) <= 0) return(0.0);
   return(buf[0]);
}

//+------------------------------------------------------------------+
//| Manage Break-Even & Trailing Stop                                |
//+------------------------------------------------------------------+
void ManageOpenPositions()
{
   double point = SymbolInfoDouble(InpSymbol, SYMBOL_POINT);
   double bid   = SymbolInfoDouble(InpSymbol, SYMBOL_BID);
   double ask   = SymbolInfoDouble(InpSymbol, SYMBOL_ASK);

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(!posInfo.SelectByIndex(i)) continue;
      if(posInfo.Symbol() != InpSymbol || posInfo.Magic() != InpMagicNumber) continue;

      ulong  ticket = posInfo.Ticket();
      double openP  = posInfo.PriceOpen();
      double sl     = posInfo.StopLoss();
      double tp     = posInfo.TakeProfit();

      if(posInfo.PositionType() == POSITION_TYPE_BUY)
      {
         double gainPts = (bid - openP) / point;
         if(InpUseBreakEven && gainPts >= InpBreakEvenPoints && (sl < openP || sl == 0))
         {
            double beSl = NormalizeDouble(openP + 15 * point, _Digits);
            trade.PositionModify(ticket, beSl, tp);
            sl = beSl;
         }
         if(InpUseTrailingStop && gainPts >= InpTrailingPoints)
         {
            double trailSl = NormalizeDouble(bid - InpTrailingPoints * point, _Digits);
            if(trailSl > sl) trade.PositionModify(ticket, trailSl, tp);
         }
      }
      else
      {
         double gainPts = (openP - ask) / point;
         if(InpUseBreakEven && gainPts >= InpBreakEvenPoints && (sl > openP || sl == 0))
         {
            double beSl = NormalizeDouble(openP - 15 * point, _Digits);
            trade.PositionModify(ticket, beSl, tp);
            sl = beSl;
         }
         if(InpUseTrailingStop && gainPts >= InpTrailingPoints)
         {
            double trailSl = NormalizeDouble(ask + InpTrailingPoints * point, _Digits);
            if(trailSl < sl || sl == 0) trade.PositionModify(ticket, trailSl, tp);
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Calculate Daily Realized Loss & Drawdown                         |
//+------------------------------------------------------------------+
bool CheckRiskGuardrails()
{
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double equity  = AccountInfoDouble(ACCOUNT_EQUITY);
   if(balance > 0)
   {
      double ddPct = MathMax(0.0, ((balance - equity) / balance) * 100.0);
      if(ddPct >= InpMaxDrawdownPct)
      {
         Print("Max Drawdown reached: ", ddPct, "%. Pausing auto trading.");
         emergencyPaused = true;
         return(false);
      }
   }

   MqlDateTime dt;
   TimeCurrent(dt);
   dt.hour = 0; dt.min = 0; dt.sec = 0;
   datetime dayStart = StructToTime(dt);
   HistorySelect(dayStart, TimeCurrent());
   double dailyPnl = 0.0;
   for(int i = 0; i < HistoryDealsTotal(); i++)
   {
      ulong dealTicket = HistoryDealGetTicket(i);
      if(HistoryDealGetInteger(dealTicket, DEAL_ENTRY) == DEAL_ENTRY_OUT &&
         HistoryDealGetInteger(dealTicket, DEAL_MAGIC) == (long)InpMagicNumber)
      {
         dailyPnl += HistoryDealGetDouble(dealTicket, DEAL_PROFIT);
      }
   }
   if(dailyPnl <= -InpDailyLossLimit)
   {
      Print("Daily Loss Limit reached ($", dailyPnl, "). Pausing auto trading.");
      emergencyPaused = true;
      return(false);
   }
   return(!emergencyPaused);
}

//+------------------------------------------------------------------+
//| Tick Handler: AI Hedging Scalping Engine                         |
//+------------------------------------------------------------------+
void OnTick()
{
   ManageOpenPositions();

   if(!remoteAutoFlag || !CheckRiskGuardrails()) return;

   int spreadPts = (int)SymbolInfoInteger(InpSymbol, SYMBOL_SPREAD);
   if(spreadPts > InpMaxSpreadPoints) return;

   double atr = GetInd(hM1Atr14, 1);
   if(atr < InpMinAtrVolatility) return;

   int buyCount = 0, sellCount = 0;
   int totalPos = CountOpenPositions(buyCount, sellCount);
   int maxCap   = MathMin(10, MathMax(1, InpMaxPositions));
   if(totalPos >= maxCap) return;

   // Multi-timeframe signals
   double m1Ema9   = GetInd(hM1Ema9, 1);
   double m1Ema21  = GetInd(hM1Ema21, 1);
   double m1Rsi    = GetInd(hM1Rsi14, 1);
   double m5Ema9   = GetInd(hM5Ema9, 1);
   double m5Ema21  = GetInd(hM5Ema21, 1);
   double m15Ema9  = GetInd(hM15Ema9, 1);
   double m15Ema21 = GetInd(hM15Ema21, 1);

   bool m5Bull  = m5Ema9 > m5Ema21;
   bool m15Bull = m15Ema9 > m15Ema21;
   bool m5Bear  = m5Ema9 < m5Ema21;
   bool m15Bear = m15Ema9 < m15Ema21;

   // Candlestick pattern on M1 closed bar 1
   double o1 = iOpen(InpSymbol, PERIOD_M1, 1);
   double c1 = iClose(InpSymbol, PERIOD_M1, 1);
   double h1 = iHigh(InpSymbol, PERIOD_M1, 1);
   double l1 = iLow(InpSymbol, PERIOD_M1, 1);
   double o2 = iOpen(InpSymbol, PERIOD_M1, 2);
   double c2 = iClose(InpSymbol, PERIOD_M1, 2);

   bool bullEngulf = (c1 > o1) && (c2 < o2) && (c1 > o2) && (o1 <= c2);
   bool bearEngulf = (c1 < o1) && (c2 > o2) && (c1 < o2) && (o1 >= c2);
   bool bullMomentum = (c1 > o1) && ((c1 - o1) > (h1 - l1) * 0.65);
   bool bearMomentum = (c1 < o1) && ((o1 - c1) > (h1 - l1) * 0.65);

   datetime barTime = iTime(InpSymbol, PERIOD_M1, 0);
   double ask = SymbolInfoDouble(InpSymbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(InpSymbol, SYMBOL_BID);
   double point = SymbolInfoDouble(InpSymbol, SYMBOL_POINT);

   double slDist = InpUseDynamicAtr ? MathMax(0.8, atr * InpAtrSlMultiplier) : InpFixedSlPoints * point;
   double tpDist = InpUseDynamicAtr ? MathMax(1.2, atr * InpAtrTpMultiplier) : InpFixedTpPoints * point;

   // Strictly fixed lot (anti-martingale safety)
   double lot = MathMin(5.0, MathMax(0.01, NormalizeDouble(InpLotSize, 2)));

   bool buySignal = (m1Ema9 > m1Ema21 && m5Bull && m15Bull && (bullEngulf || bullMomentum) && m1Rsi > 45 && m1Rsi < 72);
   bool hedgeBuy  = (InpAllowHedging && sellCount > 0 && bullEngulf && m1Rsi < 34);

   if((buySignal || hedgeBuy) && barTime != lastBuyBarTime && MathAbs(ask - lastBuyPrice) > 0.75)
   {
      if(InpAllowHedging || sellCount == 0)
      {
         double sl = NormalizeDouble(ask - slDist, _Digits);
         double tp = NormalizeDouble(ask + tpDist, _Digits);
         if(trade.Buy(lot, InpSymbol, ask, sl, tp, "AI_SCALPING_BOT_BUY"))
         {
            lastBuyBarTime = barTime;
            lastBuyPrice = ask;
         }
      }
   }

   bool sellSignal = (m1Ema9 < m1Ema21 && m5Bear && m15Bear && (bearEngulf || bearMomentum) && m1Rsi < 55 && m1Rsi > 28);
   bool hedgeSell  = (InpAllowHedging && buyCount > 0 && bearEngulf && m1Rsi > 66);

   if((sellSignal || hedgeSell) && barTime != lastSellBarTime && MathAbs(bid - lastSellPrice) > 0.75)
   {
      if(InpAllowHedging || buyCount == 0)
      {
         double sl = NormalizeDouble(bid + slDist, _Digits);
         double tp = NormalizeDouble(bid - tpDist, _Digits);
         if(trade.Sell(lot, InpSymbol, bid, sl, tp, "AI_SCALPING_BOT_SELL"))
         {
            lastSellBarTime = barTime;
            lastSellPrice = bid;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Timer: Sync Account, Positions, History & Commands with Backend  |
//+------------------------------------------------------------------+
void OnTimer()
{
   SyncAccountAndPositions();
   PollRemoteCommands();
}

void SendHeartbeat()
{
   string modeStr = (AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_REAL) ? "REAL" : "DEMO";
   string payload = StringFormat(
      "{\"terminalInfo\":\"MT5 Build %d\",\"brokerName\":\"%s\",\"server\":\"%s\",\"login\":\"%I64d\",\"accountMode\":\"%s\"}",
      TerminalInfoInteger(TERMINAL_BUILD),
      AccountInfoString(ACCOUNT_COMPANY),
      AccountInfoString(ACCOUNT_SERVER),
      AccountInfoInteger(ACCOUNT_LOGIN),
      modeStr
   );
   HttpPost("/heartbeat", payload);
}

void SyncAccountAndPositions()
{
   string modeStr = (AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_REAL) ? "REAL" : "DEMO";
   string posJson = "[";
   bool firstPos = true;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(!posInfo.SelectByIndex(i)) continue;
      if(posInfo.Symbol() != InpSymbol) continue;
      if(!firstPos) posJson += ",";
      firstPos = false;
      string side = (posInfo.PositionType() == POSITION_TYPE_BUY) ? "BUY" : "SELL";
      posJson += StringFormat(
         "{\"ticket\":\"%I64u\",\"type\":\"%s\",\"lotSize\":%.2f,\"entryPrice\":%.2f,\"currentPrice\":%.2f,\"stopLoss\":%.2f,\"takeProfit\":%.2f,\"profitLoss\":%.2f,\"openTime\":%I64d,\"reason\":\"%s\"}",
         posInfo.Ticket(), side, posInfo.Volume(), posInfo.PriceOpen(), posInfo.PriceCurrent(),
         posInfo.StopLoss(), posInfo.TakeProfit(), posInfo.Profit(), (long)posInfo.Time() * 1000, posInfo.Comment()
      );
   }
   posJson += "]";

   string payload = StringFormat(
      "{\"balance\":%.2f,\"equity\":%.2f,\"brokerName\":\"%s\",\"server\":\"%s\",\"login\":\"%I64d\",\"accountMode\":\"%s\",\"openPositions\":%s}",
      AccountInfoDouble(ACCOUNT_BALANCE),
      AccountInfoDouble(ACCOUNT_EQUITY),
      AccountInfoString(ACCOUNT_COMPANY),
      AccountInfoString(ACCOUNT_SERVER),
      AccountInfoInteger(ACCOUNT_LOGIN),
      modeStr,
      posJson
   );
   HttpPost("/sync", payload);
}

void PollRemoteCommands()
{
   string resp = HttpGet("/commands");
   if(StringLen(resp) == 0) return;

   double lot = MathMin(5.0, MathMax(0.01, NormalizeDouble(InpLotSize, 2)));
   double ask = SymbolInfoDouble(InpSymbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(InpSymbol, SYMBOL_BID);
   double atr = GetInd(hM1Atr14, 1);
   double slDist = MathMax(0.8, atr * InpAtrSlMultiplier);
   double tpDist = MathMax(1.2, atr * InpAtrTpMultiplier);

   if(StringFind(resp, "\"action\":\"BUY\"") >= 0)
   {
      trade.Buy(lot, InpSymbol, ask, NormalizeDouble(ask - slDist, _Digits), NormalizeDouble(ask + tpDist, _Digits), "REMOTE_APP_BUY");
   }
   if(StringFind(resp, "\"action\":\"SELL\"") >= 0)
   {
      trade.Sell(lot, InpSymbol, bid, NormalizeDouble(bid + slDist, _Digits), NormalizeDouble(bid - tpDist, _Digits), "REMOTE_APP_SELL");
   }
   if(StringFind(resp, "\"action\":\"CLOSE_ALL\"") >= 0)
   {
      CloseAllPositions();
   }
   if(StringFind(resp, "\"action\":\"EMERGENCY_STOP\"") >= 0)
   {
      remoteAutoFlag = false;
      emergencyPaused = true;
      CloseAllPositions();
   }
   if(StringFind(resp, "\"autoTrading\":true") >= 0)
   {
      remoteAutoFlag = true;
      emergencyPaused = false;
   }
   else if(StringFind(resp, "\"autoTrading\":false") >= 0)
   {
      remoteAutoFlag = false;
   }
}

string HttpPost(string path, string body)
{
   char data[];
   char result[];
   string headers = "Content-Type: application/json\r\nX-EA-Token: " + InpEaToken + "\r\n";
   string resHeaders;
   StringToCharArray(body, data, 0, StringLen(body));
   int code = WebRequest("POST", InpBackendUrl + path, headers, 3000, data, result, resHeaders);
   if(code < 200 || code >= 300) return("");
   return(CharArrayToString(result));
}

string HttpGet(string path)
{
   char data[];
   char result[];
   string headers = "X-EA-Token: " + InpEaToken + "\r\n";
   string resHeaders;
   int code = WebRequest("GET", InpBackendUrl + path, headers, 3000, data, result, resHeaders);
   if(code < 200 || code >= 300) return("");
   return(CharArrayToString(result));
}
//+------------------------------------------------------------------+
