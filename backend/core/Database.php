<?php
class Database
{
    private static ?PDO $pdo = null;

    public static function conn(): PDO
    {
        if (self::$pdo === null) {
            $c = config();
            $dsn = "mysql:host={$c['db_host']};port={$c['db_port']};dbname={$c['db_name']};charset=utf8mb4";
            try {
                self::$pdo = new PDO($dsn, $c['db_user'], $c['db_pass'], [
                    PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
                    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
                    PDO::ATTR_EMULATE_PREPARES   => false,
                    // the MySQL server may run in another zone (this PC: America/Los_Angeles):
                    // every connection uses Mogadishu time so NOW() matches PHP date()
                    PDO::MYSQL_ATTR_INIT_COMMAND => "SET time_zone = '" . ($c['db_timezone'] ?? '+03:00') . "'",
                ]);
            } catch (PDOException $e) {
                json_error('Database connection failed: ' . $e->getMessage(), 500);
            }
        }
        return self::$pdo;
    }
}

/** Run a prepared statement and return it. */
function db_query(string $sql, array $params = []): PDOStatement
{
    $st = Database::conn()->prepare($sql);
    $st->execute($params);
    return $st;
}

function db_one(string $sql, array $params = []): ?array
{
    $row = db_query($sql, $params)->fetch();
    return $row === false ? null : $row;
}

function db_all(string $sql, array $params = []): array
{
    return db_query($sql, $params)->fetchAll();
}

function db_value(string $sql, array $params = [])
{
    $v = db_query($sql, $params)->fetchColumn();
    return $v === false ? null : $v;
}

function db_insert_id(): int
{
    return (int) Database::conn()->lastInsertId();
}

/**
 * Run $fn inside a transaction. Any exception (including ApiError) rolls everything back
 * and is re-thrown, so the global handler sends the right status code.
 */
function db_tx(callable $fn)
{
    $pdo = Database::conn();
    $pdo->beginTransaction();
    try {
        $result = $fn();
        $pdo->commit();
        return $result;
    } catch (Throwable $e) {
        if ($pdo->inTransaction()) $pdo->rollBack();
        throw $e;
    }
}
