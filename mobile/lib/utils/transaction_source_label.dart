import '../l10n/app_localizations.dart';

/// Human label for a `transactions.source` value, or `null` when the source is
/// unknown/absent so callers can fall back to a source-less line.
///
/// Sources are written by four different paths (WeChat bill import, bank
/// statement import, Android notification capture, screenshot recognition), and
/// the duplicate warning compares against all of them — showing where the
/// existing record came from is what lets the user tell "same WeChat row
/// imported twice" from "the bank side of a WeChat card payment".
String? transactionSourceLabel(AppLocalizations l, String? source) {
  switch (source?.trim()) {
    case 'wechat':
      return l.aiSourceWechat;
    case 'bank':
      return l.aiSourceBank;
    case 'wechat_notify':
      return l.aiSourceWechatNotify;
    case 'bank_notify':
      return l.aiSourceBankNotify;
    case 'ai_receipt':
      return l.aiSourceReceipt;
    case 'user':
      return l.aiSourceManual;
    case 'seed':
      return l.aiSourceSeed;
    case 'imported':
      return l.aiSourceImported;
    case 'server':
      return l.aiSourceServer;
    case null:
    case '':
      return null;
    default:
      return l.aiSourceOther;
  }
}
