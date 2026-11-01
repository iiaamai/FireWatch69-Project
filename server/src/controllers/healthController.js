export function getRoot(req, res) {
  res.status(200).json({
    success: true,
    data: {
      service: 'FireWatch 69 API',
      message: 'Use /api for REST endpoints. Officials web is hosted separately (e.g. Vercel).',
      health: '/api/health',
    },
  });
}

export function getHealth(req, res) {
  res.status(200).json({
    success: true,
    data: { status: 'ok' },
  });
}
