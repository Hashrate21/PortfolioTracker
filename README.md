# Investment Tracker

Personal desktop ledger for stock trades and the wheel strategy. Data is entered by hand and stored on this computer. There is no broker connection, no live price feed, and no fetched exchange rates.

CAD cash and USD cash are tracked separately. Each trade is recorded in the stock's own currency and changes that currency's cash. A position's adjusted cost base and profit or loss stay in that same currency.

The ledger starts with Margin, TFSA, and RSP accounts. You can add and rename accounts. Each entry belongs to one account, and the same stock held in two accounts keeps a separate adjusted cost base in each account.

## Run it

Install [Flutter](https://docs.flutter.dev/get-started/install) with desktop support, then from this folder:

```bash
flutter pub get
flutter run -d linux
```

On macOS use `flutter run -d macos`. On Windows use `flutter run -d windows`.

The project targets Dart 3.13 / Flutter 3.47 or newer.

The ledger file is saved in the app support directory as `ledger.json`. To keep the file somewhere else:

```bash
INVESTMENT_TRACKER_DATA="$HOME/investment-tracker/ledger.json" flutter run -d linux
```

## What it tracks

- CAD and USD deposits and withdrawals
- Currency conversions, using the amounts out and in from the broker
- Transfers of cash between accounts
- Margin interest, which reduces cash and is not added to adjusted cost base
- Income such as dividends, securities lending rebates, and interest earned on cash. Income adds to cash and counts as a gain. It is not a deposit. Linked income also appears in that stock's history and profit or loss, including after the shares are sold
- Stock buys and sells
- Covered calls: sell to open, buy to close, expire worthless, assignment
- Short puts: sell to open, buy to close, expire worthless, assignment
- Long calls and puts
- Open positions, closed stocks, and per-stock trade history
- A cash statement for CAD or USD, listing every cash movement and a running balance that matches the cash card
- A deposits statement for CAD or USD, listing deposits and withdrawals and a running net that matches the net deposits card. One account also lists transfers in and out. All accounts leaves transfers out, because they do not change combined net deposits
- Portfolio open positions listed separately for CAD and USD, each with its own total
- A standalone Premium Pricer tab for judging a typed option premium. It does not read or write the ledger

## Premium Pricer

The Premium Pricer is a separate tab. You type the stock price, strike, expiry or days to expiry, and your own volatility estimate. Bid, ask, and implied volatility are optional. Fair value is an American binomial price at your volatility. A European Black-Scholes-Merton price is shown for reference. When both bid and ask are entered, a range bar places the mid and the fair value against that spread. Breakeven, capital at risk, and return on capital use the fair value as the premium. Last inputs are saved in `pricer.json`, beside the ledger and separate from it. The figures are a model estimate, not advice.

## Accounting

Totals are shown separately for CAD and USD. There is no combined total.

- Net deposits = deposits − withdrawals, per currency. In one account, a transfer in counts as money in and a transfer out counts as money out. In All accounts, transfers do not change net deposits
- Portfolio value = cash + adjusted cost base of open shares + option premiums added back on shares still held + long options held at cost, per currency
- Gain/loss = portfolio value − net deposits, adjusted so a currency conversion is not treated as a gain or loss
- Margin cash may go negative. Interest reduces that cash and is not added to adjusted cost base
- Income increases cash in its currency and counts as a gain. It does not change net deposits, any position's adjusted cost base, or the premium add-back. Income linked to a stock counts toward that stock's profit or loss in that account only
- Commissions reduce cash in the trade currency when paid and are not added to adjusted cost base
- A covered call premium lowers ACB and counts as a gain once the call is opened. Buying the call back reverses part of that. Expiry keeps the reduced ACB. The add-back stops when the shares are sold or called away
- A short put premium is a gain when the put is opened. Assignment buys the shares at the strike and lowers starting ACB by the net put premium, which is added back while those shares are held
- A bought option leaves cash immediately. Gain or loss is counted when it is sold or expires
