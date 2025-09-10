// server.js - Servidor Node.js para recibir evidencias (versión con debugging)
const express = require('express');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const cors = require('cors');

const app = express();
const PORT = 3000;

// Middleware con logging
app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Middleware para logging de requests
app.use((req, res, next) => {
  console.log(`📨 ${new Date().toLocaleTimeString()} - ${req.method} ${req.url}`);
  if (req.body && Object.keys(req.body).length > 0) {
    console.log('📝 Body:', JSON.stringify(req.body, null, 2));
  }
  next();
});

// Crear directorio para evidencias si no existe
const evidenciasDir = path.join(__dirname, 'evidencias');
console.log(`📁 Directorio de evidencias: ${evidenciasDir}`);

if (!fs.existsSync(evidenciasDir)) {
  fs.mkdirSync(evidenciasDir, { recursive: true });
  console.log('✅ Directorio de evidencias creado');
} else {
  console.log('✅ Directorio de evidencias existe');
}

// Configuración de multer para subida de archivos
const storage = multer.diskStorage({
  destination: function (req, file, cb) {
    try {
      console.log('📂 Configurando destino del archivo...');
      
      // Crear subdirectorio por fecha
      const today = new Date().toISOString().split('T')[0]; // YYYY-MM-DD
      const dayDir = path.join(evidenciasDir, today);
      
      console.log(`📅 Directorio del día: ${dayDir}`);
      
      if (!fs.existsSync(dayDir)) {
        fs.mkdirSync(dayDir, { recursive: true });
        console.log(`✅ Directorio del día creado: ${dayDir}`);
      }
      
      cb(null, dayDir);
    } catch (error) {
      console.error('❌ Error en destination:', error);
      cb(error);
    }
  },
  filename: function (req, file, cb) {
    try {
      console.log('📝 Configurando nombre del archivo...');
      console.log('📄 Archivo original:', file.originalname);
      console.log('📋 Datos del formulario:', req.body);
      
      // Generar nombre único: envioId_telefono_timestamp.extension
      const { envio_id, telefono } = req.body;
      const timestamp = Date.now();
      const extension = path.extname(file.originalname);
      const filename = `${envio_id}_${telefono}_${timestamp}${extension}`;
      
      console.log(`📁 Nombre final: ${filename}`);
      cb(null, filename);
    } catch (error) {
      console.error('❌ Error en filename:', error);
      cb(error);
    }
  }
});

// Filtro para validar tipos de archivo
const fileFilter = (req, file, cb) => {
  try {
    console.log('🔍 Validando tipo de archivo...');
    console.log('📄 Archivo:', file.originalname);
    console.log('🏷️ Mimetype:', file.mimetype);
    
    // Tipos de archivo permitidos más amplios
    const allowedExtensions = /\.(jpeg|jpg|png|gif|mp4|mov|avi|wmv)$/i;
    const allowedMimetypes = [
      'image/jpeg',
      'image/jpg', 
      'image/png',
      'image/gif',
      'video/mp4',
      'video/quicktime',
      'video/x-msvideo',
      'video/x-ms-wmv',
      // Agregar tipos adicionales comunes
      'image/pjpeg',
      'video/avi',
      'video/msvideo',
      'application/octet-stream' // Para archivos sin mimetype específico
    ];
    
    const extname = allowedExtensions.test(file.originalname.toLowerCase());
    const mimetype = allowedMimetypes.includes(file.mimetype.toLowerCase()) || file.mimetype.startsWith('image/') || file.mimetype.startsWith('video/');

    console.log(`📝 Extensión válida: ${extname}`);
    console.log(`🏷️ Mimetype válido: ${mimetype}`);
    console.log(`📋 Mimetype recibido: ${file.mimetype}`);

    // Ser más permisivo - aceptar si tiene extensión válida O mimetype válido
    if (extname || mimetype) {
      console.log('✅ Archivo válido (extensión o mimetype correcto)');
      return cb(null, true);
    } else {
      console.log('❌ Archivo inválido - ni extensión ni mimetype son válidos');
      cb(new Error(`Tipo de archivo no válido. Recibido: ${file.mimetype}, Archivo: ${file.originalname}`));
    }
  } catch (error) {
    console.error('❌ Error en fileFilter:', error);
    cb(error);
  }
};

const upload = multer({
  storage: storage,
  limits: {
    fileSize: 100 * 1024 * 1024, // 100MB máximo
  },
  fileFilter: fileFilter
});

// Ruta de health check
app.get('/api/health', (req, res) => {
  console.log('🏥 Health check solicitado');
  res.json({
    status: 'ok',
    message: 'Servidor de evidencias funcionando correctamente',
    timestamp: new Date().toISOString(),
    directorio: evidenciasDir
  });
});

// Ruta para subir evidencias
app.post('/api/evidencias/upload', (req, res) => {
  console.log('\n🚀 === INICIO DE SUBIDA DE EVIDENCIA ===');
  console.log('⏰ Timestamp:', new Date().toLocaleString());
  
  upload.single('evidencia')(req, res, (err) => {
    if (err) {
      console.error('❌ Error en multer:', err);
      return res.status(400).json({
        error: 'Error al procesar archivo',
        details: err.message
      });
    }

    try {
      console.log('📁 Archivo procesado por multer');
      
      if (!req.file) {
        console.error('❌ No se recibió ningún archivo');
        return res.status(400).json({
          error: 'No se recibió ningún archivo'
        });
      }

      console.log('📄 Información del archivo:');
      console.log('  - Nombre original:', req.file.originalname);
      console.log('  - Nombre final:', req.file.filename);
      console.log('  - Tamaño:', req.file.size, 'bytes');
      console.log('  - Ruta:', req.file.path);
      console.log('  - Mimetype:', req.file.mimetype);

      const { envio_id, telefono, tipo_evidencia, fecha_subida } = req.body;

      console.log('📋 Datos del formulario:');
      console.log('  - Envío ID:', envio_id);
      console.log('  - Teléfono:', telefono);
      console.log('  - Tipo evidencia:', tipo_evidencia);
      console.log('  - Fecha subida:', fecha_subida);

      if (!envio_id || !telefono || !tipo_evidencia) {
        console.error('❌ Faltan datos requeridos');
        return res.status(400).json({
          error: 'Faltan datos requeridos: envio_id, telefono, tipo_evidencia'
        });
      }

      // Información del archivo subido
      const fileInfo = {
        envio_id: envio_id,
        telefono: telefono,
        tipo_evidencia: tipo_evidencia,
        filename: req.file.filename,
        originalname: req.file.originalname,
        size: req.file.size,
        path: req.file.path,
        fecha_subida: fecha_subida || new Date().toISOString(),
        timestamp_servidor: new Date().toISOString()
      };

      // Guardar metadatos en archivo JSON
      const metadataFile = path.join(path.dirname(req.file.path), `${req.file.filename}.json`);
      console.log('💾 Guardando metadatos en:', metadataFile);
      
      fs.writeFileSync(metadataFile, JSON.stringify(fileInfo, null, 2));
      console.log('✅ Metadatos guardados');

      // Log en consola para monitoreo
      console.log(`📸 Nueva evidencia recibida:
    - Envío: ${envio_id}
    - Teléfono: ${telefono}
    - Tipo: ${tipo_evidencia}
    - Archivo: ${req.file.filename}
    - Tamaño: ${(req.file.size / (1024 * 1024)).toFixed(2)} MB
    - Fecha: ${new Date().toLocaleString('es-MX')}
    `);

      const response = {
        success: true,
        message: 'Evidencia subida correctamente',
        file_path: req.file.path,
        file_url: `/api/evidencias/view/${req.file.filename}`,
        metadata: fileInfo
      };

      console.log('✅ Respuesta exitosa:', JSON.stringify(response, null, 2));
      console.log('🏁 === FIN DE SUBIDA DE EVIDENCIA ===\n');

      res.json(response);

    } catch (error) {
      console.error('💥 Error interno al subir evidencia:', error);
      console.error('📚 Stack trace:', error.stack);
      res.status(500).json({
        error: 'Error interno del servidor',
        details: error.message
      });
    }
  });
});

// Ruta para ver evidencias (servir archivos)
app.get('/api/evidencias/view/:filename', (req, res) => {
  try {
    const filename = req.params.filename;
    console.log(`🖼️ Solicitando archivo: ${filename}`);
    
    // Buscar el archivo en todos los subdirectorios de fecha
    const findFile = (dir) => {
      if (!fs.existsSync(dir)) return null;
      
      const items = fs.readdirSync(dir);
      
      for (const item of items) {
        const itemPath = path.join(dir, item);
        
        if (!fs.existsSync(itemPath)) continue;
        
        const stat = fs.statSync(itemPath);
        
        if (stat.isDirectory()) {
          const found = findFile(itemPath);
          if (found) return found;
        } else if (item === filename) {
          return itemPath;
        }
      }
      return null;
    };

    const filePath = findFile(evidenciasDir);
    console.log(`🔍 Archivo encontrado en: ${filePath}`);
    
    if (!filePath || !fs.existsSync(filePath)) {
      console.log('❌ Archivo no encontrado');
      return res.status(404).json({
        error: 'Archivo no encontrado'
      });
    }

    // Determinar tipo de contenido
    const ext = path.extname(filePath).toLowerCase();
    let contentType = 'application/octet-stream';
    
    if (['.jpg', '.jpeg'].includes(ext)) contentType = 'image/jpeg';
    else if (ext === '.png') contentType = 'image/png';
    else if (ext === '.gif') contentType = 'image/gif';
    else if (ext === '.mp4') contentType = 'video/mp4';
    else if (ext === '.mov') contentType = 'video/quicktime';
    else if (ext === '.avi') contentType = 'video/x-msvideo';

    console.log(`📄 Sirviendo archivo con Content-Type: ${contentType}`);
    res.setHeader('Content-Type', contentType);
    res.sendFile(filePath);

  } catch (error) {
    console.error('❌ Error al servir archivo:', error);
    res.status(500).json({
      error: 'Error al acceder al archivo',
      details: error.message
    });
  }
});

// Ruta para listar evidencias por envío
app.get('/api/evidencias/envio/:envioId', (req, res) => {
  try {
    const envioId = req.params.envioId;
    console.log(`📋 Listando evidencias para envío: ${envioId}`);
    const evidencias = [];

    // Función recursiva para buscar archivos
    const buscarEvidencias = (dir) => {
      if (!fs.existsSync(dir)) return;
      
      const items = fs.readdirSync(dir);
      
      for (const item of items) {
        const itemPath = path.join(dir, item);
        
        if (!fs.existsSync(itemPath)) continue;
        
        const stat = fs.statSync(itemPath);
        
        if (stat.isDirectory()) {
          buscarEvidencias(itemPath);
        } else if (item.startsWith(envioId) && item.endsWith('.json')) {
          try {
            // Leer metadatos
            const metadata = JSON.parse(fs.readFileSync(itemPath, 'utf8'));
            evidencias.push(metadata);
          } catch (jsonError) {
            console.error(`❌ Error al leer JSON ${itemPath}:`, jsonError);
          }
        }
      }
    };

    buscarEvidencias(evidenciasDir);
    console.log(`📊 Encontradas ${evidencias.length} evidencias`);

    res.json({
      envio_id: envioId,
      total_evidencias: evidencias.length,
      evidencias: evidencias.sort((a, b) => new Date(b.timestamp_servidor) - new Date(a.timestamp_servidor))
    });

  } catch (error) {
    console.error('❌ Error al listar evidencias:', error);
    res.status(500).json({
      error: 'Error al obtener evidencias',
      details: error.message
    });
  }
});

// Ruta para obtener estadísticas
app.get('/api/estadisticas', (req, res) => {
  try {
    console.log('📊 Generando estadísticas...');
    let totalArchivos = 0;
    let totalTamano = 0;
    const tiposArchivo = {};
    const evidenciasPorDia = {};

    // Función recursiva para contar archivos
    const contarArchivos = (dir) => {
      if (!fs.existsSync(dir)) return;
      
      const items = fs.readdirSync(dir);
      
      for (const item of items) {
        const itemPath = path.join(dir, item);
        
        if (!fs.existsSync(itemPath)) continue;
        
        const stat = fs.statSync(itemPath);
        
        if (stat.isDirectory()) {
          contarArchivos(itemPath);
        } else if (!item.endsWith('.json')) {
          totalArchivos++;
          totalTamano += stat.size;
          
          const ext = path.extname(item).toLowerCase();
          tiposArchivo[ext] = (tiposArchivo[ext] || 0) + 1;
          
          const fecha = path.basename(path.dirname(itemPath));
          if (fecha.match(/^\d{4}-\d{2}-\d{2}$/)) {
            evidenciasPorDia[fecha] = (evidenciasPorDia[fecha] || 0) + 1;
          }
        }
      }
    };

    contarArchivos(evidenciasDir);

    const stats = {
      total_archivos: totalArchivos,
      tamano_total_mb: (totalTamano / (1024 * 1024)).toFixed(2),
      tipos_archivo: tiposArchivo,
      evidencias_por_dia: evidenciasPorDia,
      timestamp: new Date().toISOString()
    };

    console.log('📊 Estadísticas generadas:', JSON.stringify(stats, null, 2));
    res.json(stats);

  } catch (error) {
    console.error('❌ Error al obtener estadísticas:', error);
    res.status(500).json({
      error: 'Error al obtener estadísticas',
      details: error.message
    });
  }
});

// Manejo de errores de multer
app.use((error, req, res, next) => {
  console.error('🚨 Error de middleware:', error);
  
  if (error instanceof multer.MulterError) {
    if (error.code === 'LIMIT_FILE_SIZE') {
      return res.status(400).json({
        error: 'El archivo es demasiado grande (máx. 100MB)'
      });
    }
  }
  
  res.status(500).json({
    error: 'Error del servidor',
    details: error.message
  });
});

// Ruta por defecto
app.get('/', (req, res) => {
  console.log('🏠 Página principal solicitada');
  res.json({
    message: 'Servidor de Evidencias TracTodo',
    version: '1.0.0',
    status: 'funcionando',
    directorio_evidencias: evidenciasDir,
    endpoints: {
      health: '/api/health',
      upload: '/api/evidencias/upload',
      view: '/api/evidencias/view/:filename',
      list: '/api/evidencias/envio/:envioId',
      stats: '/api/estadisticas'
    }
  });
});

// Manejo de rutas no encontradas
app.use('*', (req, res) => {
  console.log(`❓ Ruta no encontrada: ${req.method} ${req.originalUrl}`);
  res.status(404).json({
    error: 'Ruta no encontrada',
    ruta_solicitada: req.originalUrl,
    metodo: req.method
  });
});

// Iniciar servidor
app.listen(PORT, '0.0.0.0', () => {
  console.log(`
🚀 Servidor de Evidencias TracTodo iniciado
📡 Puerto: ${PORT}
📁 Directorio de evidencias: ${evidenciasDir}
🌐 Accesible desde: http://localhost:${PORT}
⏰ Iniciado: ${new Date().toLocaleString('es-MX')}

📝 Endpoints disponibles:
   GET  /                               - Información del servidor
   GET  /api/health                     - Health check
   POST /api/evidencias/upload          - Subir evidencia
   GET  /api/evidencias/view/:filename  - Ver evidencia
   GET  /api/evidencias/envio/:envioId  - Listar evidencias por envío
   GET  /api/estadisticas               - Estadísticas del servidor
  `);
});

// Manejo graceful del cierre del servidor
process.on('SIGTERM', () => {
  console.log('🛑 Cerrando servidor...');
  process.exit(0);
});

process.on('SIGINT', () => {
  console.log('🛑 Cerrando servidor...');
  process.exit(0);
});