```mermaid
erDiagram
    %% Упрощённая схема БД Scanbox v2.1

    route_sheets ||--o{ operation_link_route : "has many"
    operations ||--o{ operation_link_route : "used in"
    operation_link_route ||--o{ production_plan : "planned"
    operation_link_route ||--o{ worker_events : "performed"
    
    route_sheets {
        int route_id PK
        varchar route_code UK
        varchar route_name
        varchar shop_number
    }
    
    operations {
        int operation_id PK
        varchar operation_code UK
        varchar operation_name
        decimal norm_time
    }
    
    operation_link_route {
        int link_id PK
        int route_id FK
        int operation_id FK
    }
    
    production_plan {
        int plan_id PK
        date date
        varchar shop_number
        int operation_link_route_id FK
        int planned_qty
        decimal planned_time
    }
    
    worker_events {
        bigint event_id PK
        int worker_id FK
        int event_type_id FK
        datetime event_start_time
        datetime event_stop_time
        int operation_link_route_id FK
    }
```

## Ключевые изменения:

### ❌ Удалено из operation_link_route:
- `created_by_worker_id` (FK → workers)
- `created_at` (DATETIME)

### ❌ Удалено из operations:
- `route_id` (FK → route_sheets)

### ✅ Изменено в production_plan:
- Удалены: `route_id`, `operation_id`
- Добавлено: `operation_link_route_id` (FK → operation_link_route)

## Логика связей:

1. **operations** - чистый справочник операций (без привязки к маршруткам)
2. **operation_link_route** - таблица связи M:N между маршрутками и операциями
3. **production_plan** - план ссылается на конкретную связку через `link_id`
4. **worker_events** - события работника привязаны к связке через `operation_link_route_id`
