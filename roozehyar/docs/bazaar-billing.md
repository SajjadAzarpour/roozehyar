# Fastino Bazaar subscriptions

The app's default Release configuration includes the developer-supplied Bazaar
RSA public verification key and these paid subscription product IDs:

| Plan | Product ID | Paid duration |
| --- | --- | --- |
| شروع | `starter` | 1 calendar month |
| ریتم | `ritm` | 3 calendar months |
| تعادل | `balance` | 6 calendar months |
| همراه | `hamrah` | 12 calendar months |

Create these as subscription products for the existing Android package
`ir.roozehyar.roozehyar`. Configure the same durations in the Bazaar developer
panel, with no additional market introductory trial. The app grants its own
one-time 30-day (720-hour) trial from first launch and preserves the original
timestamp during updates. Prices displayed at checkout come from Bazaar.

`lib/domain/subscription/subscription_plan.dart` contains the defaults. Existing
`BAZAAR_*` Dart environment overrides still work; an explicit empty key or
product ID, or duplicate product IDs, disables checkout. `config/bazaar.example.json`
remains a blank override template and must not be used for production builds
without filling every field.

Poolakey 2.2.0 uses the subscription inventory and checkout APIs with local
security checks enabled. Every live or cached receipt also passes native RSA
signature verification, package/product/state/token validation and exact
comparison of cached entitlement fields against the signed receipt. Canceled,
unsigned, invalid and unrelated purchases cannot grant paid access.

Build from `F:\Keto_Fasting\roozehyar`:

```powershell
E:\Flutter\flutter\bin\flutter.bat build apk --release
```

Release 1.0.1+2 keeps the existing application ID, data files and signing key.
The APK retains the image/native compression that keeps it below 100 MB.
Unit/widget tests cover configuration, receipt rejection, cancellation,
restoration, expiry and the trial boundary. A real checkout must additionally be
tested through Bazaar using the registered app, products and a test account;
local tests do not establish that the developer-panel products are published.
