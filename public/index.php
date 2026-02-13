<?php
// Habilitar visualización de errores para depuración
ini_set("display_errors", 1);
ini_set("display_startup_errors", 1);
error_reporting(E_ALL);

// Headers CORS
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: GET, POST, PUT, DELETE, PATCH, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type, Access-Control-Allow-Headers, Authorization, X-Requested-With");
header("Content-Type: application/json; charset=UTF-8");

// Manejar preflight requests
if ($_SERVER["REQUEST_METHOD"] == "OPTIONS") {
    http_response_code(200);
    exit();
}

try {
    require_once __DIR__ . "/../core/Router.php";
    require_once __DIR__ . "/../resources/v1/UsuarioResource.php";
    require_once __DIR__ . "/../resources/v1/ProductResource.php";

    $router = new Router("v1", "");
    $usuarioResource = new UsuarioResource();
    $productResource = new ProductResource();

    // Rutas para usuarios (nuevas)
    $router->addRoute("GET", "/usuarios", [$usuarioResource, "index"]);
    $router->addRoute("GET", "/usuarios/{id}", [$usuarioResource, "show"]);
    $router->addRoute("POST", "/usuarios", [$usuarioResource, "store"]);
    $router->addRoute("PUT", "/usuarios/{id}", [$usuarioResource, "update"]);
    $router->addRoute("DELETE", "/usuarios/{id}", [$usuarioResource, "destroy"]);

    // Rutas para productos (se mantienen)
    $router->addRoute("GET", "/products", [$productResource, "index"]);
    $router->addRoute("GET", "/products/{id}", [$productResource, "show"]);
    $router->addRoute("POST", "/products", [$productResource, "store"]);
    $router->addRoute("PUT", "/products/{id}", [$productResource, "update"]);
    $router->addRoute("DELETE", "/products/{id}", [$productResource, "destroy"]);
    $router->addRoute("PATCH", "/products/{id}/stock", [$productResource, "updateStock"]);

    $router->dispatch();
    
} catch (Exception $e) {
    http_response_code(500);
    echo json_encode([
        "status" => "error",
        "message" => $e->getMessage(),
        "file" => $e->getFile(),
        "line" => $e->getLine()
    ]);
}
?>
