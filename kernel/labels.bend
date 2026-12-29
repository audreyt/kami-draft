# Every fixed string that can reach the output, and nothing else.
# `kami-draft labels` prints this table; a law says that `all` lists every one.

import Base

type Label is Data:
  Rehearsal{}
  Title{}
  HeadSteps{}
  HeadAudience{}
  HeadBackground{}
  HeadSource{}
  NewLine{}
  Bullet{}
  Colon{}
  Comma{}
  Space{}
  ParenOpen{}
  ParenClose{}
  At{}
  RowStart{}
  Cell{}
  RowEnd{}
  StepsHead{}
  StepsRule{}
  AudienceHead{}
  AudienceRule{}
  QuoteMark{}
  Dot{}
  DigitZero{}
  AiaPrefix{}
  AiaVersion{}
  CodeEAI{}
  CodePAI{}
  CodeHAb{}
  CodePh{}
  CodeEh{}
  CodeNc{}
  CodeHin{}
  CodeR{}
  CodeNr{}
  NameEAI{}
  NamePAI{}
  NameHAb{}
  NamePh{}
  NameEh{}
  NameNc{}
  NameHin{}
  NameR{}
  NameNr{}
  FieldProportion{}
  FieldContributions{}
  FieldInitiative{}
  FieldReview{}
  FieldApplication{}
  FieldModel{}
  FieldSha{}
  FieldLanguage{}
  FieldAuthor{}
  FieldAuthorInput{}
  FieldThread{}
  FieldDrafts{}
  FieldNetwork{}
  LoopbackOnly{}
  NotSandboxed{}
  Program{}
  Version{}
  PurposeReply{}
  PurposeReaders{}
  PurposeQuestions{}
  PurposeExplain{}
  PurposeJudging{}
  Rejected{}
  ServedAs{}

def text(l: Label) -> String:
  match l:
    case Rehearsal{}:
      "Rehearsal on an invented example"
    case Title{}:
      "# AI attribution"
    case HeadSteps{}:
      "## How this letter was made"
    case HeadAudience{}:
      "## Audience simulation"
    case HeadBackground{}:
      "## Background"
    case HeadSource{}:
      "### "
    case NewLine{}:
      "\n"
    case Bullet{}:
      "- "
    case Colon{}:
      ": "
    case Comma{}:
      ", "
    case Space{}:
      " "
    case ParenOpen{}:
      "("
    case ParenClose{}:
      ")"
    case At{}:
      "@"
    case RowStart{}:
      "| "
    case Cell{}:
      " | "
    case RowEnd{}:
      " |"
    case StepsHead{}:
      "| Step | Purpose | Model | Tokens in | Tokens out |"
    case StepsRule{}:
      "| --- | --- | --- | --- | --- |"
    case AudienceHead{}:
      "| Reader | Question | P(answered) |"
    case AudienceRule{}:
      "| --- | --- | --- |"
    case QuoteMark{}:
      "> "
    case Dot{}:
      "."
    case DigitZero{}:
      "0"
    case AiaPrefix{}:
      "AIA"
    case AiaVersion{}:
      "v1.0"
    case CodeEAI{}:
      "EAI"
    case CodePAI{}:
      "PAI"
    case CodeHAb{}:
      "HAb"
    case CodePh{}:
      "Ph"
    case CodeEh{}:
      "Eh"
    case CodeNc{}:
      "Nc"
    case CodeHin{}:
      "Hin"
    case CodeR{}:
      "R"
    case CodeNr{}:
      "Nr"
    case NameEAI{}:
      "Entirely AI"
    case NamePAI{}:
      "Primarily AI"
    case NameHAb{}:
      "Human-AI blend"
    case NamePh{}:
      "Primarily human"
    case NameEh{}:
      "Entirely human"
    case NameNc{}:
      "New content"
    case NameHin{}:
      "Human-initiated"
    case NameR{}:
      "Reviewed"
    case NameNr{}:
      "No human review"
    case FieldProportion{}:
      "Proportion of AI use"
    case FieldContributions{}:
      "AI contributions"
    case FieldInitiative{}:
      "Initiative"
    case FieldReview{}:
      "Human review"
    case FieldApplication{}:
      "AI application used"
    case FieldModel{}:
      "Model used"
    case FieldSha{}:
      "sha256"
    case FieldLanguage{}:
      "Language"
    case FieldAuthor{}:
      "Author"
    case FieldAuthorInput{}:
      "Author input"
    case FieldThread{}:
      "Thread messages used"
    case FieldDrafts{}:
      "Drafts excluded"
    case FieldNetwork{}:
      "Network"
    case LoopbackOnly{}:
      "loopback only"
    case NotSandboxed{}:
      "not sandboxed"
    case Program{}:
      "kami-draft"
    case Version{}:
      "0.1.0"
    case PurposeReply{}:
      "Reply"
    case PurposeReaders{}:
      "Readers"
    case PurposeQuestions{}:
      "Reader questions"
    case PurposeExplain{}:
      "Explanation"
    case PurposeJudging{}:
      "Audience judgement"
    case Rejected{}:
      " (rejected)"
    case ServedAs{}:
      "served as "

def all() -> List<&2, Label>:
  [Rehearsal{}, Title{}, HeadSteps{}, HeadAudience{}, HeadBackground{}, HeadSource{}, NewLine{}, Bullet{}, Colon{}, Comma{}, Space{}, ParenOpen{}, ParenClose{}, At{}, RowStart{}, Cell{}, RowEnd{}, StepsHead{}, StepsRule{}, AudienceHead{}, AudienceRule{}, QuoteMark{}, Dot{}, DigitZero{}, AiaPrefix{}, AiaVersion{}, CodeEAI{}, CodePAI{}, CodeHAb{}, CodePh{}, CodeEh{}, CodeNc{}, CodeHin{}, CodeR{}, CodeNr{}, NameEAI{}, NamePAI{}, NameHAb{}, NamePh{}, NameEh{}, NameNc{}, NameHin{}, NameR{}, NameNr{}, FieldProportion{}, FieldContributions{}, FieldInitiative{}, FieldReview{}, FieldApplication{}, FieldModel{}, FieldSha{}, FieldLanguage{}, FieldAuthor{}, FieldAuthorInput{}, FieldThread{}, FieldDrafts{}, FieldNetwork{}, LoopbackOnly{}, NotSandboxed{}, Program{}, Version{}, PurposeReply{}, PurposeReaders{}, PurposeQuestions{}, PurposeExplain{}, PurposeJudging{}, Rejected{}, ServedAs{}]
