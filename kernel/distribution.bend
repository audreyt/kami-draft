# Pins for the shipped fixture and its third-party material. These constrain
# the distribution check, not the engines or sources in a user's own job.
import Base

def pinned(+job_revision: String, receipt_revision: String) -> Bool:
  Bool.and(String.eq(job_revision, "4d2a73ca8369c6a209918fe82a27b9d1861bd5c4"), String.eq(job_revision, receipt_revision))

def licensed(attributed: Bool, digest: String) -> Bool:
  Bool.and(attributed, String.eq(digest, "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30"))
