String mapFirebaseErrorCode(String code) {
  switch (code) {
    case 'permission-denied':
      return 'Permission denied. Please sign in again.';
    case 'unavailable':
      return 'Service temporarily unavailable. Try again.';
    case 'network-request-failed':
      return 'Network error. Check your connection.';
    case 'invalid-argument':
      return 'Invalid request. Please review your input.';
    case 'not-found':
      return 'Requested data was not found.';
    case 'already-exists':
      return 'Resource already exists.';
    case 'resource-exhausted':
      return 'Too many requests. Please wait and try again.';
    default:
      return 'Unexpected server error. Please try again.';
  }
}
