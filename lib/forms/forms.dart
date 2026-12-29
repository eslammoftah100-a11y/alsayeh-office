/// قائمة قوالب الطلبات المدمجة. محرك القوالب كله داخل lib/forms ولا يعتمد على باقي التطبيق.
library;

import 'eta/clearance.dart';
import 'eta/dispute.dart';
import 'eta/settlement.dart';
import 'eta/field_visit.dart';
import 'eta/replacement.dart';
import 'eta/renew.dart';
import 'eta/data_change.dart';
import 'eta/legal_entities.dart';
import 'eta/natural_persons.dart';
import 'eta/appeal.dart';
import 'eta/cessation.dart';
import 'eta/refund.dart';
import 'eta/advance_payments.dart';
import 'eta/ereceipt.dart';
import 'eta/simplified.dart';
import 'form_dsl.dart';

export 'form_dsl.dart';
export 'eta/simplified.dart' show kLaw6RequestId, kLaw6WithdrawalId, kLaw6NoInvoiceId, kLaw6Basis;
export 'custom.dart';
export 'form_paint.dart' show FormStyle, renderForm, renderFormChecked, FormPages, FormRenderException, formPdfFromPages, formPixelPrint, lastFormRenderTries, formPdf, pngOf, formInputLimits, inputRule, FInputRule, isPlaceholderValue, fyEndOf;
export 'form_docx.dart' show formDocx;
export 'office_logo.dart';
export 'arabic_words.dart' show amountInWords;
export 'eta/appeal.dart' show kAppealFormTypes, kAppealTaxTypes, kAppealTaxOf;
export 'eta/refund.dart' show RefundSheet, RefundCol, refundSheetOf, kRefundPurchasesId, kRefundCustomsId, kRefundIncomeId;
export 'arabic_words.dart' show amountText;
export 'eta/cessation.dart' show kStopTypes;
export 'eta/dispute.dart' show disputeForm, kDisputeId, kDisputeTaxBoxes, kDisputeForums;
export 'form_demo.dart' show demoValues, demoText;

/// [lawNo] و[lawYear] رقم وسنة قانون إنهاء المنازعات (قابلان للتعديل من المالك/المدير).
List<FormDef> builtInForms({String lawNo = '152', String lawYear = '2026'}) => [disputeForm(lawNo: lawNo, lawYear: lawYear), formClearance, formSettlement, formFieldVisit, formReplacement, formRenew, formDataChange, formLegalEntities, formNaturalPersons, formAppeal, formCessation,
  // 1.31: نماذج الموسوعة لمكاتب المحاسبة (قراره 2026-12-25): رد الضريبة 5، والدفعات المقدمة 1 و4، والإيصال الإلكتروني 2
  formRefundDeclaration, formRefundCertificate, formRefundPurchases, formRefundCustoms, formRefundIncome,
  formAdvanceRequest, formAdvanceWithdrawal,
  formReceiptJoin, formReceiptAuth,
  // 1.47: قانون 6 لسنة 2025
  formSimplifiedRequest, formSimplifiedWithdrawal, formNoInvoice];
