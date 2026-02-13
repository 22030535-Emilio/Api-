FROM php:8.2-apache

# Instalar extensiones de PHP necesarias
RUN docker-php-ext-install pdo pdo_mysql

# Habilitar mod_rewrite de Apache
RUN a2enmod rewrite

# Crear la estructura de directorios
RUN mkdir -p /var/www/html/config
RUN mkdir -p /var/www/html/core
RUN mkdir -p /var/www/html/models
RUN mkdir -p /var/www/html/resources/v1
RUN mkdir -p /var/www/html/public

# Configurar ServerName para evitar el warning
RUN echo "ServerName localhost" >> /etc/apache2/apache2.conf

# Configurar el virtual host
RUN echo "<VirtualHost *:80>\n\
    ServerName localhost\n\
    DocumentRoot /var/www/html/public\n\
    <Directory /var/www/html/public>\n\
        Options -Indexes +FollowSymLinks\n\
        AllowOverride All\n\
        Require all granted\n\
    </Directory>\n\
    ErrorLog \${APACHE_LOG_DIR}/error.log\n\
    CustomLog \${APACHE_LOG_DIR}/access.log combined\n\
</VirtualHost>" > /etc/apache2/sites-available/000-default.conf

# Crear database.php
RUN echo '<?php\n\
class Database\n\
{\n\
    private $host;\n\
    private $db_name;\n\
    private $username;\n\
    private $password;\n\
    public $conn;\n\
\n\
    public function __construct()\n\
    {\n\
        $this->host = getenv("DB_HOST") ?: "db";\n\
        $this->db_name = getenv("DB_NAME") ?: "topicosweb";\n\
        $this->username = getenv("DB_USER") ?: "web_user";\n\
        $this->password = getenv("DB_PASSWORD") ?: "web_password";\n\
    }\n\
\n\
    public function getConnection()\n\
    {\n\
        $this->conn = null;\n\
        try {\n\
            $this->conn = new PDO(\n\
                "mysql:host=" . $this->host . ";dbname=" . $this->db_name . ";charset=utf8mb4",\n\
                $this->username,\n\
                $this->password,\n\
                [\n\
                    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,\n\
                    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,\n\
                    PDO::ATTR_EMULATE_PREPARES => false\n\
                ]\n\
            );\n\
        } catch (PDOException $e) {\n\
            error_log("Error de conexión: " . $e->getMessage());\n\
            throw new Exception("Error de conexión a la base de datos: " . $e->getMessage());\n\
        }\n\
        return $this->conn;\n\
    }\n\
}\n\
?>' > /var/www/html/config/database.php

# Crear Router.php
RUN echo '<?php\n\
class Router\n\
{\n\
    private $routes = [];\n\
    private $version;\n\
    private $basePath;\n\
\n\
    public function __construct($version = "v1", $basePath = "")\n\
    {\n\
        $this->version = $version;\n\
        $this->basePath = rtrim($basePath, "/");\n\
    }\n\
\n\
    public function addRoute($method, $path, $handler)\n\
    {\n\
        $this->routes[] = [\n\
            "method" => strtoupper($method),\n\
            "path" => "/api/{$this->version}" . $path,\n\
            "handler" => $handler\n\
        ];\n\
    }\n\
\n\
    public function dispatch()\n\
    {\n\
        $method = $_SERVER["REQUEST_METHOD"];\n\
        $uri = parse_url($_SERVER["REQUEST_URI"], PHP_URL_PATH);\n\
\n\
        if (!empty($this->basePath) && strpos($uri, $this->basePath) === 0) {\n\
            $uri = substr($uri, strlen($this->basePath));\n\
        }\n\
\n\
        // Asegurar que la URI comience con /\n\
        $uri = "/" . ltrim($uri, "/");\n\
\n\
        foreach ($this->routes as $route) {\n\
            $pattern = preg_replace("/\{[a-zA-Z0-9_]+\}/", "([a-zA-Z0-9_-]+)", $route["path"]);\n\
            $pattern = "#^" . $pattern . "$#";\n\
\n\
            if ($route["method"] === $method && preg_match($pattern, $uri, $matches)) {\n\
                array_shift($matches);\n\
                return call_user_func_array($route["handler"], $matches);\n\
            }\n\
        }\n\
\n\
        http_response_code(404);\n\
        echo json_encode(["message" => "Ruta no encontrada", "uri" => $uri]);\n\
    }\n\
}\n\
?>' > /var/www/html/core/Router.php

# Crear Usuario.php (NUEVO)
RUN echo '<?php\n\
class Usuario\n\
{\n\
    private $conn;\n\
    private $table_name = "usuarios";\n\
\n\
    public $id;\n\
    public $n_control;\n\
    public $name;\n\
    public $entry_date;\n\
\n\
    public function __construct($db)\n\
    {\n\
        $this->conn = $db;\n\
    }\n\
\n\
    public function create()\n\
    {\n\
        $query = "INSERT INTO " . $this->table_name . " \n\
                  SET n_control=:n_control, name=:name, entry_date=:entry_date";\n\
\n\
        $stmt = $this->conn->prepare($query);\n\
        \n\
        $this->n_control = htmlspecialchars(strip_tags($this->n_control));\n\
        $this->name = htmlspecialchars(strip_tags($this->name));\n\
        $this->entry_date = date("Y-m-d H:i:s");\n\
        \n\
        $stmt->bindParam(":n_control", $this->n_control);\n\
        $stmt->bindParam(":name", $this->name);\n\
        $stmt->bindParam(":entry_date", $this->entry_date);\n\
        \n\
        if ($stmt->execute()) {\n\
            $this->id = $this->conn->lastInsertId();\n\
            return true;\n\
        }\n\
        return false;\n\
    }\n\
\n\
    public function read()\n\
    {\n\
        $query = "SELECT id, n_control, name, entry_date \n\
                  FROM " . $this->table_name . " \n\
                  ORDER BY entry_date DESC";\n\
\n\
        $stmt = $this->conn->prepare($query);\n\
        $stmt->execute();\n\
        return $stmt;\n\
    }\n\
\n\
    public function readOne()\n\
    {\n\
        $query = "SELECT id, n_control, name, entry_date \n\
                  FROM " . $this->table_name . " \n\
                  WHERE id = :id \n\
                  LIMIT 1";\n\
\n\
        $stmt = $this->conn->prepare($query);\n\
        $stmt->bindParam(":id", $this->id);\n\
        $stmt->execute();\n\
        \n\
        $row = $stmt->fetch(PDO::FETCH_ASSOC);\n\
        if ($row) {\n\
            $this->n_control = $row["n_control"];\n\
            $this->name = $row["name"];\n\
            $this->entry_date = $row["entry_date"];\n\
            return true;\n\
        }\n\
        return false;\n\
    }\n\
\n\
    public function update()\n\
    {\n\
        $query = "UPDATE " . $this->table_name . " \n\
                  SET n_control = :n_control, name = :name \n\
                  WHERE id = :id";\n\
\n\
        $stmt = $this->conn->prepare($query);\n\
        \n\
        $this->n_control = htmlspecialchars(strip_tags($this->n_control));\n\
        $this->name = htmlspecialchars(strip_tags($this->name));\n\
        $this->id = htmlspecialchars(strip_tags($this->id));\n\
        \n\
        $stmt->bindParam(":n_control", $this->n_control);\n\
        $stmt->bindParam(":name", $this->name);\n\
        $stmt->bindParam(":id", $this->id);\n\
        \n\
        if ($stmt->execute()) return true;\n\
        return false;\n\
    }\n\
\n\
    public function delete()\n\
    {\n\
        $query = "DELETE FROM " . $this->table_name . " WHERE id = :id";\n\
\n\
        $stmt = $this->conn->prepare($query);\n\
        $this->id = htmlspecialchars(strip_tags($this->id));\n\
        $stmt->bindParam(":id", $this->id);\n\
        \n\
        if ($stmt->execute()) return true;\n\
        return false;\n\
    }\n\
\n\
    public function findByControl()\n\
    {\n\
        $query = "SELECT id, n_control, name, entry_date \n\
                  FROM " . $this->table_name . " \n\
                  WHERE n_control = :n_control \n\
                  LIMIT 1";\n\
\n\
        $stmt = $this->conn->prepare($query);\n\
        $stmt->bindParam(":n_control", $this->n_control);\n\
        $stmt->execute();\n\
        return $stmt;\n\
    }\n\
}\n\
?>' > /var/www/html/models/Usuario.php

# Crear Product.php (se mantiene)
RUN echo '<?php\n\
class Product\n\
{\n\
    private $conn;\n\
    private $table_name = "productos";\n\
    public $id;\n\
    public $sku;\n\
    public $name;\n\
    public $description;\n\
    public $price;\n\
    public $stock;\n\
    public $created_at;\n\
    public $updated_at;\n\
\n\
    public function __construct($db)\n\
    {\n\
        $this->conn = $db;\n\
    }\n\
\n\
    public function create()\n\
    {\n\
        $query = "INSERT INTO " . $this->table_name . " SET sku=:sku, name=:name, description=:description, price=:price, stock=:stock, created_at=:created_at";\n\
        $stmt = $this->conn->prepare($query);\n\
        \n\
        $this->sku = htmlspecialchars(strip_tags($this->sku));\n\
        $this->name = htmlspecialchars(strip_tags($this->name));\n\
        $this->description = htmlspecialchars(strip_tags($this->description));\n\
        $this->price = htmlspecialchars(strip_tags($this->price));\n\
        $this->stock = htmlspecialchars(strip_tags($this->stock));\n\
        $this->created_at = date("Y-m-d H:i:s");\n\
        \n\
        $stmt->bindParam(":sku", $this->sku);\n\
        $stmt->bindParam(":name", $this->name);\n\
        $stmt->bindParam(":description", $this->description);\n\
        $stmt->bindParam(":price", $this->price);\n\
        $stmt->bindParam(":stock", $this->stock);\n\
        $stmt->bindParam(":created_at", $this->created_at);\n\
        \n\
        if ($stmt->execute()) {\n\
            $this->id = $this->conn->lastInsertId();\n\
            return true;\n\
        }\n\
        return false;\n\
    }\n\
\n\
    public function read()\n\
    {\n\
        $query = "SELECT id, sku, name, description, price, stock, created_at, updated_at FROM " . $this->table_name . " ORDER BY created_at DESC";\n\
        $stmt = $this->conn->prepare($query);\n\
        $stmt->execute();\n\
        return $stmt;\n\
    }\n\
\n\
    public function readOne()\n\
    {\n\
        $query = "SELECT id, sku, name, description, price, stock, created_at, updated_at FROM " . $this->table_name . " WHERE id = :id LIMIT 1";\n\
        $stmt = $this->conn->prepare($query);\n\
        $stmt->bindParam(":id", $this->id);\n\
        $stmt->execute();\n\
        \n\
        $row = $stmt->fetch(PDO::FETCH_ASSOC);\n\
        if ($row) {\n\
            $this->sku = $row["sku"];\n\
            $this->name = $row["name"];\n\
            $this->description = $row["description"];\n\
            $this->price = $row["price"];\n\
            $this->stock = $row["stock"];\n\
            $this->created_at = $row["created_at"];\n\
            $this->updated_at = $row["updated_at"];\n\
            return true;\n\
        }\n\
        return false;\n\
    }\n\
\n\
    public function update()\n\
    {\n\
        $query = "UPDATE " . $this->table_name . " SET sku = :sku, name = :name, description = :description, price = :price, stock = :stock WHERE id = :id";\n\
        $stmt = $this->conn->prepare($query);\n\
        \n\
        $this->sku = htmlspecialchars(strip_tags($this->sku));\n\
        $this->name = htmlspecialchars(strip_tags($this->name));\n\
        $this->description = htmlspecialchars(strip_tags($this->description));\n\
        $this->price = htmlspecialchars(strip_tags($this->price));\n\
        $this->stock = htmlspecialchars(strip_tags($this->stock));\n\
        $this->id = htmlspecialchars(strip_tags($this->id));\n\
        \n\
        $stmt->bindParam(":sku", $this->sku);\n\
        $stmt->bindParam(":name", $this->name);\n\
        $stmt->bindParam(":description", $this->description);\n\
        $stmt->bindParam(":price", $this->price);\n\
        $stmt->bindParam(":stock", $this->stock);\n\
        $stmt->bindParam(":id", $this->id);\n\
        \n\
        if ($stmt->execute()) return true;\n\
        return false;\n\
    }\n\
\n\
    public function delete()\n\
    {\n\
        $query = "DELETE FROM " . $this->table_name . " WHERE id = :id";\n\
        $stmt = $this->conn->prepare($query);\n\
        $this->id = htmlspecialchars(strip_tags($this->id));\n\
        $stmt->bindParam(":id", $this->id);\n\
        \n\
        if ($stmt->execute()) return true;\n\
        return false;\n\
    }\n\
\n\
    public function updateStock()\n\
    {\n\
        $query = "UPDATE " . $this->table_name . " SET stock = :stock WHERE id = :id";\n\
        $stmt = $this->conn->prepare($query);\n\
        $this->stock = htmlspecialchars(strip_tags($this->stock));\n\
        $this->id = htmlspecialchars(strip_tags($this->id));\n\
        $stmt->bindParam(":stock", $this->stock);\n\
        $stmt->bindParam(":id", $this->id);\n\
        \n\
        if ($stmt->execute()) return true;\n\
        return false;\n\
    }\n\
}\n\
?>' > /var/www/html/models/Product.php

# Crear UsuarioResource.php (NUEVO)
RUN echo '<?php\n\
require_once __DIR__ . "/../../models/Usuario.php";\n\
\n\
class UsuarioResource\n\
{\n\
    private $db;\n\
    private $usuario;\n\
\n\
    public function __construct()\n\
    {\n\
        require_once __DIR__ . "/../../config/database.php";\n\
        $database = new Database();\n\
        $this->db = $database->getConnection();\n\
        $this->usuario = new Usuario($this->db);\n\
    }\n\
\n\
    public function index()\n\
    {\n\
        try {\n\
            $stmt = $this->usuario->read();\n\
            $usuarios = $stmt->fetchAll(PDO::FETCH_ASSOC);\n\
            echo json_encode(["status" => "success", "data" => $usuarios]);\n\
        } catch (Exception $e) {\n\
            http_response_code(500);\n\
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);\n\
        }\n\
    }\n\
\n\
    public function show($id)\n\
    {\n\
        try {\n\
            $this->usuario->id = $id;\n\
            if ($this->usuario->readOne()) {\n\
                echo json_encode([\n\
                    "status" => "success", \n\
                    "data" => [\n\
                        "id" => $this->usuario->id, \n\
                        "n_control" => $this->usuario->n_control,\n\
                        "name" => $this->usuario->name, \n\
                        "entry_date" => $this->usuario->entry_date\n\
                    ]\n\
                ]);\n\
            } else {\n\
                http_response_code(404);\n\
                echo json_encode(["status" => "error", "message" => "Usuario no encontrado"]);\n\
            }\n\
        } catch (Exception $e) {\n\
            http_response_code(500);\n\
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);\n\
        }\n\
    }\n\
\n\
    public function store()\n\
    {\n\
        try {\n\
            $data = json_decode(file_get_contents("php://input"));\n\
            \n\
            if (empty($data->n_control) || empty($data->name)) {\n\
                http_response_code(400);\n\
                echo json_encode(["status" => "error", "message" => "Número de control y nombre son requeridos"]);\n\
                return;\n\
            }\n\
\n\
            // Verificar si el número de control ya existe\n\
            $this->usuario->n_control = $data->n_control;\n\
            $checkStmt = $this->usuario->findByControl();\n\
            if ($checkStmt->rowCount() > 0) {\n\
                http_response_code(409);\n\
                echo json_encode(["status" => "error", "message" => "El número de control ya existe"]);\n\
                return;\n\
            }\n\
            \n\
            $this->usuario->n_control = $data->n_control;\n\
            $this->usuario->name = $data->name;\n\
            \n\
            if ($this->usuario->create()) {\n\
                http_response_code(201);\n\
                echo json_encode([\n\
                    "status" => "success", \n\
                    "message" => "Usuario creado",\n\
                    "data" => ["id" => $this->usuario->id]\n\
                ]);\n\
            } else {\n\
                http_response_code(500);\n\
                echo json_encode(["status" => "error", "message" => "Error al crear usuario"]);\n\
            }\n\
        } catch (Exception $e) {\n\
            http_response_code(500);\n\
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);\n\
        }\n\
    }\n\
\n\
    public function update($id)\n\
    {\n\
        try {\n\
            $data = json_decode(file_get_contents("php://input"));\n\
            \n\
            $this->usuario->id = $id;\n\
            \n\
            // Verificar si el usuario existe\n\
            if (!$this->usuario->readOne()) {\n\
                http_response_code(404);\n\
                echo json_encode(["status" => "error", "message" => "Usuario no encontrado"]);\n\
                return;\n\
            }\n\
\n\
            // Si se actualiza el número de control, verificar que no exista\n\
            if (isset($data->n_control) && $data->n_control != $this->usuario->n_control) {\n\
                $tempUsuario = new Usuario($this->db);\n\
                $tempUsuario->n_control = $data->n_control;\n\
                $checkStmt = $tempUsuario->findByControl();\n\
                if ($checkStmt->rowCount() > 0) {\n\
                    http_response_code(409);\n\
                    echo json_encode(["status" => "error", "message" => "El número de control ya existe"]);\n\
                    return;\n\
                }\n\
            }\n\
            \n\
            $this->usuario->n_control = $data->n_control ?? $this->usuario->n_control;\n\
            $this->usuario->name = $data->name ?? $this->usuario->name;\n\
            \n\
            if ($this->usuario->update()) {\n\
                echo json_encode(["status" => "success", "message" => "Usuario actualizado"]);\n\
            } else {\n\
                http_response_code(500);\n\
                echo json_encode(["status" => "error", "message" => "Error al actualizar"]);\n\
            }\n\
        } catch (Exception $e) {\n\
            http_response_code(500);\n\
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);\n\
        }\n\
    }\n\
\n\
    public function destroy($id)\n\
    {\n\
        try {\n\
            $this->usuario->id = $id;\n\
            \n\
            if (!$this->usuario->readOne()) {\n\
                http_response_code(404);\n\
                echo json_encode(["status" => "error", "message" => "Usuario no encontrado"]);\n\
                return;\n\
            }\n\
            \n\
            if ($this->usuario->delete()) {\n\
                echo json_encode(["status" => "success", "message" => "Usuario eliminado"]);\n\
            } else {\n\
                http_response_code(500);\n\
                echo json_encode(["status" => "error", "message" => "Error al eliminar"]);\n\
            }\n\
        } catch (Exception $e) {\n\
            http_response_code(500);\n\
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);\n\
        }\n\
    }\n\
}\n\
?>' > /var/www/html/resources/v1/UsuarioResource.php

# Crear ProductResource.php (se mantiene)
RUN echo '<?php\n\
require_once __DIR__ . "/../../models/Product.php";\n\
\n\
class ProductResource\n\
{\n\
    private $db;\n\
    private $product;\n\
\n\
    public function __construct()\n\
    {\n\
        require_once __DIR__ . "/../../config/database.php";\n\
        $database = new Database();\n\
        $this->db = $database->getConnection();\n\
        $this->product = new Product($this->db);\n\
    }\n\
\n\
    public function index()\n\
    {\n\
        try {\n\
            $stmt = $this->product->read();\n\
            $products = $stmt->fetchAll(PDO::FETCH_ASSOC);\n\
            echo json_encode(["status" => "success", "data" => $products]);\n\
        } catch (Exception $e) {\n\
            http_response_code(500);\n\
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);\n\
        }\n\
    }\n\
\n\
    public function show($id)\n\
    {\n\
        try {\n\
            $this->product->id = $id;\n\
            if ($this->product->readOne()) {\n\
                echo json_encode([\n\
                    "status" => "success", \n\
                    "data" => [\n\
                        "id" => $this->product->id, \n\
                        "sku" => $this->product->sku, \n\
                        "name" => $this->product->name, \n\
                        "description" => $this->product->description, \n\
                        "price" => $this->product->price, \n\
                        "stock" => $this->product->stock, \n\
                        "created_at" => $this->product->created_at, \n\
                        "updated_at" => $this->product->updated_at\n\
                    ]\n\
                ]);\n\
            } else {\n\
                http_response_code(404);\n\
                echo json_encode(["status" => "error", "message" => "Producto no encontrado"]);\n\
            }\n\
        } catch (Exception $e) {\n\
            http_response_code(500);\n\
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);\n\
        }\n\
    }\n\
\n\
    public function store()\n\
    {\n\
        try {\n\
            $data = json_decode(file_get_contents("php://input"));\n\
            $this->product->sku = $data->sku;\n\
            $this->product->name = $data->name;\n\
            $this->product->description = $data->description ?? "";\n\
            $this->product->price = $data->price;\n\
            $this->product->stock = $data->stock ?? 0;\n\
            \n\
            if ($this->product->create()) {\n\
                http_response_code(201);\n\
                echo json_encode(["status" => "success", "message" => "Producto creado"]);\n\
            } else {\n\
                http_response_code(500);\n\
                echo json_encode(["status" => "error", "message" => "Error al crear producto"]);\n\
            }\n\
        } catch (Exception $e) {\n\
            http_response_code(500);\n\
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);\n\
        }\n\
    }\n\
\n\
    public function update($id)\n\
    {\n\
        try {\n\
            $data = json_decode(file_get_contents("php://input"));\n\
            $this->product->id = $id;\n\
            $this->product->sku = $data->sku ?? $this->product->sku;\n\
            $this->product->name = $data->name ?? $this->product->name;\n\
            $this->product->description = $data->description ?? $this->product->description;\n\
            $this->product->price = $data->price ?? $this->product->price;\n\
            $this->product->stock = $data->stock ?? $this->product->stock;\n\
            \n\
            if ($this->product->update()) {\n\
                echo json_encode(["status" => "success", "message" => "Producto actualizado"]);\n\
            } else {\n\
                http_response_code(500);\n\
                echo json_encode(["status" => "error", "message" => "Error al actualizar"]);\n\
            }\n\
        } catch (Exception $e) {\n\
            http_response_code(500);\n\
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);\n\
        }\n\
    }\n\
\n\
    public function destroy($id)\n\
    {\n\
        try {\n\
            $this->product->id = $id;\n\
            if ($this->product->delete()) {\n\
                echo json_encode(["status" => "success", "message" => "Producto eliminado"]);\n\
            } else {\n\
                http_response_code(500);\n\
                echo json_encode(["status" => "error", "message" => "Error al eliminar"]);\n\
            }\n\
        } catch (Exception $e) {\n\
            http_response_code(500);\n\
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);\n\
        }\n\
    }\n\
\n\
    public function updateStock($id)\n\
    {\n\
        try {\n\
            $data = json_decode(file_get_contents("php://input"));\n\
            $this->product->id = $id;\n\
            $this->product->stock = $data->stock;\n\
            \n\
            if ($this->product->updateStock()) {\n\
                echo json_encode(["status" => "success", "message" => "Stock actualizado"]);\n\
            } else {\n\
                http_response_code(500);\n\
                echo json_encode(["status" => "error", "message" => "Error al actualizar stock"]);\n\
            }\n\
        } catch (Exception $e) {\n\
            http_response_code(500);\n\
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);\n\
        }\n\
    }\n\
}\n\
?>' > /var/www/html/resources/v1/ProductResource.php

# Crear index.php (ACTUALIZADO con rutas para usuarios)
RUN echo '<?php\n\
// Habilitar visualización de errores para depuración\n\
ini_set("display_errors", 1);\n\
ini_set("display_startup_errors", 1);\n\
error_reporting(E_ALL);\n\
\n\
// Headers CORS\n\
header("Access-Control-Allow-Origin: *");\n\
header("Access-Control-Allow-Methods: GET, POST, PUT, DELETE, PATCH, OPTIONS");\n\
header("Access-Control-Allow-Headers: Content-Type, Access-Control-Allow-Headers, Authorization, X-Requested-With");\n\
header("Content-Type: application/json; charset=UTF-8");\n\
\n\
// Manejar preflight requests\n\
if ($_SERVER["REQUEST_METHOD"] == "OPTIONS") {\n\
    http_response_code(200);\n\
    exit();\n\
}\n\
\n\
try {\n\
    require_once __DIR__ . "/../core/Router.php";\n\
    require_once __DIR__ . "/../resources/v1/UsuarioResource.php";\n\
    require_once __DIR__ . "/../resources/v1/ProductResource.php";\n\
\n\
    $router = new Router("v1", "");\n\
    $usuarioResource = new UsuarioResource();\n\
    $productResource = new ProductResource();\n\
\n\
    // Rutas para usuarios (español)\n\
    $router->addRoute("GET", "/usuarios", [$usuarioResource, "index"]);\n\
    $router->addRoute("GET", "/usuarios/{id}", [$usuarioResource, "show"]);\n\
    $router->addRoute("POST", "/usuarios", [$usuarioResource, "store"]);\n\
    $router->addRoute("PUT", "/usuarios/{id}", [$usuarioResource, "update"]);\n\
    $router->addRoute("DELETE", "/usuarios/{id}", [$usuarioResource, "destroy"]);\n\
\n\
    // Rutas para productos (inglés)\n\
    $router->addRoute("GET", "/products", [$productResource, "index"]);\n\
    $router->addRoute("GET", "/products/{id}", [$productResource, "show"]);\n\
    $router->addRoute("POST", "/products", [$productResource, "store"]);\n\
    $router->addRoute("PUT", "/products/{id}", [$productResource, "update"]);\n\
    $router->addRoute("DELETE", "/products/{id}", [$productResource, "destroy"]);\n\
    $router->addRoute("PATCH", "/products/{id}/stock", [$productResource, "updateStock"]);\n\
\n\
    $router->dispatch();\n\
    \n\
} catch (Exception $e) {\n\
    http_response_code(500);\n\
    echo json_encode([\n\
        "status" => "error",\n\
        "message" => $e->getMessage(),\n\
        "file" => $e->getFile(),\n\
        "line" => $e->getLine()\n\
    ]);\n\
}\n\
?>' > /var/www/html/public/index.php

# Crear .htaccess
RUN echo '<IfModule mod_rewrite.c>\n\
    RewriteEngine On\n\
    RewriteCond %{REQUEST_FILENAME} !-f\n\
    RewriteCond %{REQUEST_FILENAME} !-d\n\
    RewriteRule ^(.*)$ index.php [QSA,L]\n\
</IfModule>\n\
\n\
Options -Indexes\n\
\n\
<IfModule mod_headers.c>\n\
    Header set Access-Control-Allow-Origin "*"\n\
    Header set Access-Control-Allow-Methods "GET, POST, PUT, DELETE, PATCH, OPTIONS"\n\
    Header set Access-Control-Allow-Headers "Content-Type, Access-Control-Allow-Headers, Authorization, X-Requested-With"\n\
</IfModule>' > /var/www/html/public/.htaccess

# Configurar permisos
RUN chown -R www-data:www-data /var/www/html \
    && chmod -R 755 /var/www/html

# Exponer puerto 80
EXPOSE 80

# Comando para iniciar Apache
CMD ["apache2-foreground"]