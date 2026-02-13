<?php
// resources/v1/ProductResource.php
require_once 'models/Product.php';

class ProductResource
{
    private $db;
    private $product;

    public function __construct()
    {
        require_once 'config/database.php';
        $database = new Database();
        $this->db = $database->getConnection();
        $this->product = new Product($this->db);
    }

    // GET /products - Listar todos los productos
    public function index()
    {
        try {
            $stmt = $this->product->read();
            $products = $stmt->fetchAll(PDO::FETCH_ASSOC);
            
            http_response_code(200);
            echo json_encode([
                'status' => 'success',
                'data' => $products
            ]);
        } catch (Exception $e) {
            http_response_code(500);
            echo json_encode([
                'status' => 'error',
                'message' => 'Error al obtener productos: ' . $e->getMessage()
            ]);
        }
    }

    // GET /products/{id} - Obtener un producto específico
    public function show($params)
    {
        try {
            if (!isset($params['id'])) {
                http_response_code(400);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'ID de producto no proporcionado'
                ]);
                return;
            }

            $this->product->id = $params['id'];
            
            if ($this->product->readOne()) {
                http_response_code(200);
                echo json_encode([
                    'status' => 'success',
                    'data' => [
                        'id' => $this->product->id,
                        'sku' => $this->product->sku,
                        'name' => $this->product->name,
                        'description' => $this->product->description,
                        'price' => $this->product->price,
                        'stock' => $this->product->stock,
                        'created_at' => $this->product->created_at,
                        'updated_at' => $this->product->updated_at
                    ]
                ]);
            } else {
                http_response_code(404);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'Producto no encontrado'
                ]);
            }
        } catch (Exception $e) {
            http_response_code(500);
            echo json_encode([
                'status' => 'error',
                'message' => 'Error al obtener producto: ' . $e->getMessage()
            ]);
        }
    }

    // POST /products - Crear nuevo producto
    public function store()
    {
        try {
            $data = json_decode(file_get_contents("php://input"));

            if (!$data) {
                http_response_code(400);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'Datos no válidos'
                ]);
                return;
            }

            // Validar campos requeridos
            if (empty($data->sku) || empty($data->name) || empty($data->price)) {
                http_response_code(400);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'SKU, nombre y precio son campos requeridos'
                ]);
                return;
            }

            // Verificar si el SKU ya existe
            $this->product->sku = $data->sku;
            $checkStmt = $this->product->findBySku();
            if ($checkStmt->rowCount() > 0) {
                http_response_code(409);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'El SKU ya existe'
                ]);
                return;
            }

            // Asignar valores
            $this->product->sku = $data->sku;
            $this->product->name = $data->name;
            $this->product->description = $data->description ?? '';
            $this->product->price = $data->price;
            $this->product->stock = $data->stock ?? 0;

            if ($this->product->create()) {
                http_response_code(201);
                echo json_encode([
                    'status' => 'success',
                    'message' => 'Producto creado exitosamente',
                    'data' => [
                        'id' => $this->product->id,
                        'sku' => $this->product->sku,
                        'name' => $this->product->name
                    ]
                ]);
            } else {
                http_response_code(500);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'No se pudo crear el producto'
                ]);
            }
        } catch (Exception $e) {
            http_response_code(500);
            echo json_encode([
                'status' => 'error',
                'message' => 'Error al crear producto: ' . $e->getMessage()
            ]);
        }
    }

    // PUT /products/{id} - Actualizar producto
    public function update($params)
    {
        try {
            if (!isset($params['id'])) {
                http_response_code(400);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'ID de producto no proporcionado'
                ]);
                return;
            }

            $data = json_decode(file_get_contents("php://input"));

            if (!$data) {
                http_response_code(400);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'Datos no válidos'
                ]);
                return;
            }

            // Verificar si el producto existe
            $this->product->id = $params['id'];
            if (!$this->product->readOne()) {
                http_response_code(404);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'Producto no encontrado'
                ]);
                return;
            }

            // Si se actualiza SKU, verificar que no exista
            if (isset($data->sku) && $data->sku != $this->product->sku) {
                $tempProduct = new Product($this->db);
                $tempProduct->sku = $data->sku;
                $checkStmt = $tempProduct->findBySku();
                if ($checkStmt->rowCount() > 0) {
                    http_response_code(409);
                    echo json_encode([
                        'status' => 'error',
                        'message' => 'El SKU ya existe'
                    ]);
                    return;
                }
            }

            // Actualizar solo los campos proporcionados
            $this->product->sku = $data->sku ?? $this->product->sku;
            $this->product->name = $data->name ?? $this->product->name;
            $this->product->description = $data->description ?? $this->product->description;
            $this->product->price = $data->price ?? $this->product->price;
            $this->product->stock = $data->stock ?? $this->product->stock;

            if ($this->product->update()) {
                http_response_code(200);
                echo json_encode([
                    'status' => 'success',
                    'message' => 'Producto actualizado exitosamente'
                ]);
            } else {
                http_response_code(500);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'No se pudo actualizar el producto'
                ]);
            }
        } catch (Exception $e) {
            http_response_code(500);
            echo json_encode([
                'status' => 'error',
                'message' => 'Error al actualizar producto: ' . $e->getMessage()
            ]);
        }
    }

    // DELETE /products/{id} - Eliminar producto
    public function destroy($params)
    {
        try {
            if (!isset($params['id'])) {
                http_response_code(400);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'ID de producto no proporcionado'
                ]);
                return;
            }

            $this->product->id = $params['id'];
            
            if (!$this->product->readOne()) {
                http_response_code(404);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'Producto no encontrado'
                ]);
                return;
            }

            if ($this->product->delete()) {
                http_response_code(200);
                echo json_encode([
                    'status' => 'success',
                    'message' => 'Producto eliminado exitosamente'
                ]);
            } else {
                http_response_code(500);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'No se pudo eliminar el producto'
                ]);
            }
        } catch (Exception $e) {
            http_response_code(500);
            echo json_encode([
                'status' => 'error',
                'message' => 'Error al eliminar producto: ' . $e->getMessage()
            ]);
        }
    }

    // PATCH /products/{id}/stock - Actualizar stock
    public function updateStock($params)
    {
        try {
            if (!isset($params['id'])) {
                http_response_code(400);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'ID de producto no proporcionado'
                ]);
                return;
            }

            $data = json_decode(file_get_contents("php://input"));

            if (!$data || !isset($data->stock)) {
                http_response_code(400);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'Stock no proporcionado'
                ]);
                return;
            }

            $this->product->id = $params['id'];
            
            if (!$this->product->readOne()) {
                http_response_code(404);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'Producto no encontrado'
                ]);
                return;
            }

            $this->product->stock = $data->stock;

            if ($this->product->updateStock()) {
                http_response_code(200);
                echo json_encode([
                    'status' => 'success',
                    'message' => 'Stock actualizado exitosamente'
                ]);
            } else {
                http_response_code(500);
                echo json_encode([
                    'status' => 'error',
                    'message' => 'No se pudo actualizar el stock'
                ]);
            }
        } catch (Exception $e) {
            http_response_code(500);
            echo json_encode([
                'status' => 'error',
                'message' => 'Error al actualizar stock: ' . $e->getMessage()
            ]);
        }
    }
}
?>