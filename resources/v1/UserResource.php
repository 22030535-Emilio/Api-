<?php
require_once __DIR__ . "/../../models/Usuario.php";

class UsuarioResource
{
    private $db;
    private $usuario;

    public function __construct()
    {
        require_once __DIR__ . "/../../config/database.php";
        $database = new Database();
        $this->db = $database->getConnection();
        $this->usuario = new Usuario($this->db);
    }

    public function index()
    {
        try {
            $stmt = $this->usuario->read();
            $usuarios = $stmt->fetchAll(PDO::FETCH_ASSOC);
            echo json_encode(["status" => "success", "data" => $usuarios]);
        } catch (Exception $e) {
            http_response_code(500);
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);
        }
    }

    public function show($id)
    {
        try {
            $this->usuario->id = $id;
            if ($this->usuario->readOne()) {
                echo json_encode([
                    "status" => "success", 
                    "data" => [
                        "id" => $this->usuario->id, 
                        "n_control" => $this->usuario->n_control,
                        "name" => $this->usuario->name, 
                        "entry_date" => $this->usuario->entry_date
                    ]
                ]);
            } else {
                http_response_code(404);
                echo json_encode(["status" => "error", "message" => "Usuario no encontrado"]);
            }
        } catch (Exception $e) {
            http_response_code(500);
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);
        }
    }

    public function store()
    {
        try {
            $data = json_decode(file_get_contents("php://input"));
            
            if (empty($data->n_control) || empty($data->name)) {
                http_response_code(400);
                echo json_encode(["status" => "error", "message" => "Número de control y nombre son requeridos"]);
                return;
            }

            // Verificar si el número de control ya existe
            $this->usuario->n_control = $data->n_control;
            $checkStmt = $this->usuario->findByControl();
            if ($checkStmt->rowCount() > 0) {
                http_response_code(409);
                echo json_encode(["status" => "error", "message" => "El número de control ya existe"]);
                return;
            }
            
            $this->usuario->n_control = $data->n_control;
            $this->usuario->name = $data->name;
            
            if ($this->usuario->create()) {
                http_response_code(201);
                echo json_encode([
                    "status" => "success", 
                    "message" => "Usuario creado",
                    "data" => ["id" => $this->usuario->id]
                ]);
            } else {
                http_response_code(500);
                echo json_encode(["status" => "error", "message" => "Error al crear usuario"]);
            }
        } catch (Exception $e) {
            http_response_code(500);
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);
        }
    }

    public function update($id)
    {
        try {
            $data = json_decode(file_get_contents("php://input"));
            
            $this->usuario->id = $id;
            
            // Verificar si el usuario existe
            if (!$this->usuario->readOne()) {
                http_response_code(404);
                echo json_encode(["status" => "error", "message" => "Usuario no encontrado"]);
                return;
            }

            // Si se actualiza el número de control, verificar que no exista
            if (isset($data->n_control) && $data->n_control != $this->usuario->n_control) {
                $tempUsuario = new Usuario($this->db);
                $tempUsuario->n_control = $data->n_control;
                $checkStmt = $tempUsuario->findByControl();
                if ($checkStmt->rowCount() > 0) {
                    http_response_code(409);
                    echo json_encode(["status" => "error", "message" => "El número de control ya existe"]);
                    return;
                }
            }
            
            $this->usuario->n_control = $data->n_control ?? $this->usuario->n_control;
            $this->usuario->name = $data->name ?? $this->usuario->name;
            
            if ($this->usuario->update()) {
                echo json_encode(["status" => "success", "message" => "Usuario actualizado"]);
            } else {
                http_response_code(500);
                echo json_encode(["status" => "error", "message" => "Error al actualizar"]);
            }
        } catch (Exception $e) {
            http_response_code(500);
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);
        }
    }

    public function destroy($id)
    {
        try {
            $this->usuario->id = $id;
            
            if (!$this->usuario->readOne()) {
                http_response_code(404);
                echo json_encode(["status" => "error", "message" => "Usuario no encontrado"]);
                return;
            }
            
            if ($this->usuario->delete()) {
                echo json_encode(["status" => "success", "message" => "Usuario eliminado"]);
            } else {
                http_response_code(500);
                echo json_encode(["status" => "error", "message" => "Error al eliminar"]);
            }
        } catch (Exception $e) {
            http_response_code(500);
            echo json_encode(["status" => "error", "message" => $e->getMessage()]);
        }
    }
}
?>