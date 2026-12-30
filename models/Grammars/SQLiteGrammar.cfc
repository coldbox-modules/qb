component extends="qb.models.Grammars.BaseGrammar" singleton {

    variables.allowBrackets = true;
    variables.allowBackticks = true;

    public boolean function supportsReturningRowsOnInsert() {
        return true;
    }

    public boolean function supportsReturningRowsOnUpdate() {
        return true;
    }

    public string function compileWhereInBulkValues( required string sqlType ) {
        return "SELECT CAST(""value"" AS #arguments.sqlType#) FROM JSON_EACH(?)";
    }

    public string function resolveWhereInBulkSqlType( required string sqlType ) {
        var normalizedType = super.resolveWhereInBulkSqlType( arguments.sqlType );
        switch ( normalizedType ) {
            case "CHAR":
            case "NCHAR":
            case "VARCHAR":
            case "NVARCHAR":
            case "LONGVARCHAR":
            case "LONGNVARCHAR":
            case "CLOB":
            case "NCLOB":
            case "DATE":
            case "TIME":
            case "TIMESTAMP":
                return "TEXT";
            case "BIT":
            case "BOOLEAN":
            case "TINYINT":
            case "SMALLINT":
            case "INTEGER":
            case "BIGINT":
            case "OTHER":
                return "INTEGER";
            case "DECIMAL":
            case "NUMERIC":
            case "REAL":
            case "FLOAT":
            case "DOUBLE":
                return "REAL";
            default:
                return normalizedType;
        }
    }

    public string function compileJsonScalar( required struct jsonPath ) {
        return "JSON_EXTRACT(#wrapJsonColumn( arguments.jsonPath )#, '#buildJsonPath( arguments.jsonPath.path )#')";
    }

    public string function compileJsonContains( required struct jsonPath ) {
        var path = buildJsonPath( arguments.jsonPath.path );
        return "EXISTS (SELECT 1 FROM JSON_EACH(#wrapJsonColumn( arguments.jsonPath )#, '#path#') WHERE ""json_each"".""value"" IS ?)";
    }

    public string function compileJsonExists( required struct jsonPath ) {
        return "JSON_TYPE(#wrapJsonColumn( arguments.jsonPath )#, '#buildJsonPath( arguments.jsonPath.path )#') IS NOT NULL";
    }

    public string function compileJsonLength( required struct jsonPath ) {
        return "JSON_ARRAY_LENGTH(#wrapJsonColumn( arguments.jsonPath )#, '#buildJsonPath( arguments.jsonPath.path )#')";
    }

    /**
     * Creates a new SQLite Query Grammar.
     *
     * @utils A collection of query utilities. Default: qb.models.Query.QueryUtils
     *
     * @return qb.models.Grammars.SQLiteGrammar
     */
    public SQLiteGrammar function init( qb.models.Query.QueryUtils utils ) {
        super.init( argumentCollection = arguments );

        variables.cteColumnsRequireParentheses = true;

        return this;
    }

    /*===================================
    =           Query Builder           =
    ===================================*/

    /**
     * Compiles the lock portion of a sql statement.
     *
     * @query The Builder instance.
     * @lockType The lock type to compile.
     *
     * @return string
     */
    private string function compileLockType( required query, required string lockType ) {
        return "";
    }

    /**
     * Compiles the offset portion of a sql statement.
     *
     * @query The Builder instance.
     * @offsetValue The offset value.
     *
     * @return string
     */
    private string function compileOffsetValue( required QueryBuilder query, offsetValue ) {
        if ( isNull( arguments.offsetValue ) ) {
            return "";
        }

        // SQLite requires LIMIT when using OFFSET. A negative integer means no limit
        if ( isNull( query.getLimitValue() ) ) {
            return "LIMIT -1 OFFSET #offsetValue#";
        }

        return "OFFSET #offsetValue#";
    }

    /**
     * Compile a Builder's query into an insert string.
     *
     * @query The Builder instance.
     * @columns The array of columns into which to insert.
     * @values The array of values to insert.
     *
     * @return string
     */
    public string function compileInsert( required QueryBuilder query, required array columns, required array values ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.query.getShouldWrapValues() );
            }

            var wrappedReturningColumns = [];
            for ( var column in arguments.query.getReturning() ) {
                wrappedReturningColumns.append( wrapColumn( column ) );
            }
            var returningColumns = wrappedReturningColumns.toList( ", " );
            var returningClause = returningColumns != "" ? " RETURNING #returningColumns#" : "";
            return super.compileInsert( argumentCollection = arguments ) & returningClause;
        } finally {
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /**
     * Compile a Builder's query into an insert string ignoring duplicate key values.
     *
     * @qb The Builder instance.
     * @columns The array of columns into which to insert.
     * @target The array of key columns to match.
     * @values The array of values to insert.
     *
     * @return string
     */
    public string function compileInsertIgnore(
        required QueryBuilder qb,
        required array columns,
        required array target,
        required array values
    ) {
        return replace(
            compileInsert( arguments.qb, arguments.columns, arguments.values ),
            "INSERT",
            "INSERT OR IGNORE",
            "one"
        );
    }

    /**
     * Compile a Builder's query into an update string.
     *
     * @query The Builder instance.
     * @columns The array of columns into which to insert.
     *
     * @return string
     */
    public string function compileUpdate(
        required QueryBuilder query,
        required array columns,
        required struct updateMap
    ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.query.getShouldWrapValues() );
            }

            var updateAssignments = [];
            for ( var column in arguments.columns ) {
                var value = arguments.updateMap[ column.original ];
                var assignment = "?";
                if ( utils.isExpression( value ) ) {
                    assignment = value.getSql();
                } else if ( utils.isBuilder( value ) ) {
                    assignment = "(#value.toSQL()#)";
                }
                updateAssignments.append( "#wrapColumn( column.formatted )# = #assignment#" );
            }
            var updateList = updateAssignments.toList( ", " );

            var updateStatement = "UPDATE #wrapQueryTable( query )# SET #updateList#";

            var joins = arguments.query.getJoins();

            if ( joins.isEmpty() ) {
                updateStatement = trim( "#updateStatement# #compileWheres( query, query.getWheres() )#" );
            }

            var wrappedReturningColumns = [];
            for ( var column in arguments.query.getReturning() ) {
                wrappedReturningColumns.append( wrapColumn( column ) );
            }
            var returningColumns = wrappedReturningColumns.toList( ", " );
            var returningClause = returningColumns != "" ? " RETURNING #returningColumns#" : "";
            var rowLimitClause = trim(
                "#compileLimitValue( query, query.getLimitValue() )# #compileOffsetValue( query, query.getOffsetValue() )#"
            );
            var trailingClauses = [];
            for ( var clause in [ returningClause, compileOrders( query, query.getOrders() ), rowLimitClause ] ) {
                clause = trim( clause );
                if ( clause != "" ) {
                    trailingClauses.append( clause );
                }
            }
            var trailingClauseSql = arrayToList( trailingClauses, " " );

            if ( joins.isEmpty() ) {
                return trim(
                    compileCommonTables( query, query.getCommonTables() ) & " " & updateStatement & " " & trailingClauseSql
                );
            }

            var joinedTables = [];
            var predicates = [];
            for ( var join in joins ) {
                joinedTables.append( wrapTable( join.getTable() ) );
                var predicate = trim( removeLeadingFilterKeyword( compileWheres( arguments.query, join.getWheres() ) ) );
                if ( predicate != "" ) {
                    predicates.append( predicate );
                }
            }
            var queryPredicate = trim(
                removeLeadingFilterKeyword( compileWheres( arguments.query, query.getWheres() ) )
            );
            if ( queryPredicate != "" ) {
                predicates.append( queryPredicate );
            }

            updateStatement &= " FROM #joinedTables.toList( ", " )#";
            if ( !predicates.isEmpty() ) {
                updateStatement &= " WHERE #predicates.toList( " AND " )#";
            }

            return trim(
                compileCommonTables( query, query.getCommonTables() ) & " " & updateStatement & " " & trailingClauseSql
            );
        } finally {
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    public array function getUpdateBindingOrder( required QueryBuilder query ) {
        return [
            "commonTables",
            "from",
            "update",
            "join",
            "where",
            "groupBy",
            "having",
            "orderBy",
            "union"
        ];
    }

    /**
     * Compile a Builder's query into a delete string.
     *
     * @query The Builder instance.
     *
     * @return string
     */
    public string function compileDelete( required QueryBuilder query ) {
        if ( !arguments.query.getJoins().isEmpty() ) {
            throw(
                type = "UnsupportedOperation",
                message = "This grammar does not support DELETE actions with JOIN clause(s)."
            );
        }

        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.query.getShouldWrapValues() );
            }

            var wrappedReturningColumns = [];
            for ( var column in arguments.query.getReturning() ) {
                wrappedReturningColumns.append( wrapColumn( column ) );
            }
            var returningColumns = wrappedReturningColumns.toList( ", " );
            var returningClause = returningColumns != "" ? " RETURNING #returningColumns#" : "";
            return trim(
                compileCommonTables( query, query.getCommonTables() ) & " DELETE FROM #wrapQueryTable( query )# #compileWheres( query, query.getWheres() )##returningClause# #compileOrders( query, query.getOrders() )# #compileLimitValue( query, query.getLimitValue() )# #compileOffsetValue( query, query.getOffsetValue() )#"
            );
        } finally {
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    public string function compileUpsert(
        required QueryBuilder qb,
        required array insertColumns,
        required array values,
        required array updateColumns,
        required any updates,
        required array target,
        QueryBuilder source,
        any deleteUnmatched = false,
        boolean matchNulls = false
    ) {
        if ( arguments.matchNulls ) {
            throw(
                type = "UnsupportedOperation",
                message = "This grammar does not support matching NULL target values during an upsert"
            );
        }
        if ( !isBoolean( arguments.deleteUnmatched ) || arguments.deleteUnmatched ) {
            throw( type = "UnsupportedOperation", message = "This grammar does not support DELETE in a upsert clause" );
        }

        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.qb.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.qb.getShouldWrapValues() );
            }

            var insertString = isNull( arguments.source ) ? super.compileInsert(
                arguments.qb,
                arguments.insertColumns,
                arguments.values
            ) : this.compileInsertUsing( arguments.qb, arguments.insertColumns, arguments.source );
            var updateString = "";
            if ( isArray( arguments.updates ) ) {
                var updateAssignments = [];
                for ( var column in arguments.updateColumns ) {
                    updateAssignments.append(
                        "#wrapColumn( column.formatted )# = EXCLUDED.#wrapColumn( column.formatted )#"
                    );
                }
                updateString = updateAssignments.toList( ", " );
            } else {
                var updateAssignments = [];
                for ( var column in arguments.updateColumns ) {
                    var equalsClause = "?";
                    if (
                        !isNull( arguments.updates[ column.original ] ) && getUtils().isExpression(
                            arguments.updates[ column.original ]
                        )
                    ) {
                        equalsClause = arguments.updates[ column.original ].getSQL();
                    }
                    updateAssignments.append( "#wrapColumn( column.formatted )# = #equalsClause#" );
                }
                updateString = updateAssignments.toList( ", " );
            }

            var wrappedTargetColumns = [];
            for ( var column in arguments.target ) {
                wrappedTargetColumns.append( wrapColumn( column.formatted ) );
            }
            var constraintString = wrappedTargetColumns.toList( ", " );

            var wrappedReturningColumns = [];
            for ( var column in arguments.qb.getReturning() ) {
                wrappedReturningColumns.append( wrapColumn( column ) );
            }
            var returningColumns = wrappedReturningColumns.toList( ", " );
            var returningClause = returningColumns != "" ? " RETURNING #returningColumns#" : "";

            return insertString & " ON CONFLICT (#constraintString#) DO UPDATE SET #updateString##returningClause#";
        } finally {
            if ( !isNull( arguments.qb.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    public string function compileConcat( required string alias, required array items ) {
        return "#arrayToList( items, " || " )# AS #wrapAlias( alias )#";
    }

    /*=====  End of Query Builder  ======*/

    /*===================================
    =           Column Types            =
    ===================================*/

    function wrapDefaultType( column ) {
        if ( shouldQuoteDefaultValue( arguments.column ) ) {
            return quoteStringLiteral( column.getDefaultValue() );
        }
        switch ( column.getType() ) {
            case "boolean":
                return column.getDefaultValue() ? 1 : 0;
            default:
                return column.getDefaultValue();
        }
    }

    function typeString( column ) {
        return "TEXT";
    }

    function typeUnicodeString( column ) {
        return typeString( argumentCollection = arguments );
    }

    function typeBigInteger( column ) {
        if ( column.getAutoIncrement() ) {
            return "INTEGER";
        }

        return "BIGINT";
    }

    function typeSmallInteger( column ) {
        if ( column.getAutoIncrement() ) {
            return "INTEGER";
        }

        return "SMALLINT";
    }

    function typeInteger( column ) {
        return "INTEGER";
    }

    function typeMediumInteger( column ) {
        if ( column.getAutoIncrement() ) {
            return "INTEGER";
        }

        return "MEDIUMINT";
    }

    function modifyUnsigned( column ) {
        return "";
    }

    function typeBit( column ) {
        return "BOOLEAN";
    }

    function typeBoolean( column ) {
        return "BOOLEAN";
    }

    public string function getBooleanSqlType() {
        return "OTHER";
    }

    public any function convertBooleanValue( required any value ) {
        return !!arguments.value;
    }

    function typeChar( column ) {
        return "VARCHAR(#column.getLength()#)";
    }

    function typeEnum( column, blueprint ) {
        return "TEXT";
    }

    function typeLineString( column, blueprint ) {
        return "TEXT";
    }

    function typePoint( column ) {
        return "TEXT";
    }

    function typePolygon( column ) {
        return "TEXT";
    }

    function typeTime( column ) {
        return "TEXT";
    }

    function typeTimeTz( column ) {
        return "TEXT";
    }

    function typeTimestamp( column ) {
        return "TEXT";
    }

    function typeTinyInteger( column ) {
        if ( column.getAutoIncrement() ) {
            return "INTEGER";
        }

        RETURN"TINYINT";
    }




    /*=====  End of Column Types  ======*/

    /*=========================================
    =            Blueprint: Create            =
    =========================================*/

    function generateAutoIncrement( column, blueprint ) {
        // SQLite does not allow the primary key defined as a constraint when using autoincrement
        if ( column.getAutoIncrement() ) {
            var nonPrimaryIndexes = [];
            for ( var index in blueprint.getIndexes() ) {
                if ( index.getType() != "primary" ) {
                    nonPrimaryIndexes.append( index );
                }
            }
            blueprint.setIndexes( nonPrimaryIndexes );
        }
        return column.getAutoIncrement() ? "PRIMARY KEY AUTOINCREMENT" : "";
    }

    function generateUniqueConstraint( column, blueprint ) {
        // SQLite does not have an enum type so we add an CHECK constraint to enforce specific values
        if ( column.getType() == "enum" ) {
            var quotedValues = [];
            for ( var value in column.getValues() ) {
                quotedValues.append( quoteStringLiteral( value ) );
            }
            var values = quotedValues.toList( ", " );
            return "CHECK (#wrapColumn( { "type": "simple", "value": column.getName() } )# IN (#values#))";
        }

        return column.getIsUnique() ? "UNIQUE" : "";
    }

    function generateDefault( column ) {
        if (
            !column.getHasDefaultValue() &&
            column.getType().findNoCase( "TIMESTAMP" ) > 0
        ) {
            if ( column.getIsNullable() ) {
                return "";
            } else {
                column.withCurrent();
            }
        }
        return super.generateDefault( column );
    }

    function indexBasic( index, blueprint ) {
        blueprint.addCommand( "addIndex", { index: index, table: blueprint.getTable() } );
        return "";
    }

    function generateComment( column ) {
        return "";
    }


    /*=====  End of Blueprint: Create  ======*/

    /*========================================
    =            Blueprint: Alter            =
    ========================================*/

    function compileModifyColumn( blueprint, commandParameters ) {
        throw( type = "UnsupportedOperation", message = "This grammar does not support modifying columns" );
    }

    function compileAddColumn( blueprint, commandParameters ) {
        if (
            !getUtils().isExpression( arguments.commandParameters.column ) &&
            structKeyExists( arguments.commandParameters.column, "getAutoIncrement" ) &&
            arguments.commandParameters.column.getAutoIncrement()
        ) {
            throw(
                type = "UnsupportedOperation",
                message = "SQLite does not support adding auto-incrementing primary-key columns to existing tables."
            );
        }
        if (
            !getUtils().isExpression( arguments.commandParameters.column ) &&
            structKeyExists( arguments.commandParameters.column, "getIsUnique" ) &&
            arguments.commandParameters.column.getIsUnique()
        ) {
            throw(
                type = "UnsupportedOperation",
                message = "SQLite does not support adding columns with inline UNIQUE constraints to existing tables."
            );
        }
        if (
            !getUtils().isExpression( arguments.commandParameters.column ) &&
            structKeyExists( arguments.commandParameters.column, "getComputedType" ) &&
            arguments.commandParameters.column.getComputedType() == "stored"
        ) {
            throw(
                type = "UnsupportedOperation",
                message = "SQLite does not support adding stored generated columns to existing tables."
            );
        }

        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return concatenate( [
                "ALTER TABLE",
                wrapTable( blueprint.getTable() ),
                "ADD COLUMN",
                compileCreateColumn( commandParameters.column, blueprint )
            ] );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileAddConstraint( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            var index = commandParameters.index;
            if ( index.getType() != "unique" ) {
                throw(
                    type = "UnsupportedOperation",
                    message = "SQLite only supports adding unique constraints to existing tables."
                );
            }
            var constraint = invoke(
                this,
                "index#index.getType()#",
                { index: index, isAlter: true, tableName: blueprint.getTable() }
            );
            return "#constraint#";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileRenameConstraint( blueprint, commandParameters ) {
        throw(
            type = "UnsupportedOperation",
            message = "This grammar does not support renaming constraints. You can drop it and add a new one with a different name."
        );
    }

    function compileDropConstraint( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            var indexName = qualifyObjectNameForTable( blueprint.getTable(), commandParameters.name );
            return "DROP INDEX #wrapTable( indexName )#";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileDropIndex( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            var indexName = qualifyObjectNameForTable( blueprint.getTable(), commandParameters.name );
            return "DROP INDEX #wrapTable( indexName )#";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileDropForeignKey( blueprint, commandParameters ) {
        throw(
            type = "UnsupportedOperation",
            message = "This grammar does not support droping foreign keys constraints."
        );
    }

    function compileRenameColumn( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return concatenate( [
                "ALTER TABLE",
                wrapTable( blueprint.getTable() ),
                "RENAME COLUMN",
                wrapColumn( { "type": "simple", "value": commandParameters.from } ),
                "TO",
                wrapColumn( { "type": "simple", "value": commandParameters.to.getName() } )
            ] );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /*=====  End of Blueprint: Alter  ======*/

    /*=======================================
    =            Blueprint: Drop            =
    =======================================*/

    function compileTableExists( tableName, schemaName = "" ) {
        var collation = variables.nativeIdentifiers ? " COLLATE NOCASE" : "";
        var sql = "SELECT 1 FROM #wrapCatalogTable( "pragma_table_list" )# WHERE #wrapColumn( { "type": "simple", "value": "type" } )# = 'table' AND #wrapColumn( { "type": "simple", "value": "name" } )# = ?#collation#";

        if ( schemaName != "" ) {
            sql &= " AND #wrapColumn( { "type": "simple", "value": "schema" } )# = ?#collation#";
        } else {
            sql &= " AND #wrapColumn( { "type": "simple", "value": "schema" } )# = 'main'";
        }
        return sql;
    }

    function compileColumnExists( table, column, schema = "" ) {
        var collation = variables.nativeIdentifiers ? " COLLATE NOCASE" : "";
        var tableInfo = variables.nativeIdentifiers ? "pragma_table_info(tl.name, tl.schema)" : "pragma_table_info(tl.name)";
        var sql = "SELECT 1 FROM #wrapCatalogTable( "pragma_table_list" )# tl JOIN #tableInfo# ti WHERE tl.#wrapColumn( { "type": "simple", "value": "type" } )# = 'table' AND tl.#wrapColumn( { "type": "simple", "value": "name" } )# = ?#collation# AND ti.#wrapColumn( { "type": "simple", "value": "name" } )# = ?#collation#";
        if ( schema != "" ) {
            sql &= " AND tl.#wrapColumn( { "type": "simple", "value": "schema" } )# = ?#collation#";
        } else {
            sql &= " AND tl.#wrapColumn( { "type": "simple", "value": "schema" } )# = 'main'";
        }
        return sql;
    }

    /*=====  End of Blueprint: Drop  ======*/

    /*===================================
    =            Index Types            =
    ===================================*/

    function indexUnique( index, tableName, isAlter = false ) {
        var wrappedReferences = [];
        for ( var column in arguments.index.getColumns() ) {
            wrappedReferences.append( wrapColumn( { "type": "simple", "value": column } ) );
        }
        var references = wrappedReferences.toList( ", " );

        if ( isAlter ) {
            return "CREATE UNIQUE INDEX #wrapValue( arguments.index.getName() )# ON #wrapTable( tableName )#(#references#)";
        } else {
            return "CONSTRAINT #wrapValue( arguments.index.getName() )# UNIQUE (#references#)";
        }
    }

    function indexPrimary( index ) {
        var wrappedReferences = [];
        for ( var column in arguments.index.getColumns() ) {
            wrappedReferences.append( wrapColumn( { "type": "simple", "value": column } ) );
        }
        var references = wrappedReferences.toList( ", " );
        return "PRIMARY KEY (#references#)";
    }

    function indexForeign( index ) {
        // FOREIGN KEY ("country_id") REFERENCES countries ("id") ON DELETE CASCADE
        var wrappedKeys = [];
        for ( var key in arguments.index.getForeignKey() ) {
            wrappedKeys.append( wrapColumn( { "type": "simple", "value": key } ) );
        }
        var keys = wrappedKeys.toList( ", " );
        var wrappedReferences = [];
        for ( var column in arguments.index.getColumns() ) {
            wrappedReferences.append( wrapColumn( { "type": "simple", "value": column } ) );
        }
        var references = wrappedReferences.toList( ", " );
        return arrayToList(
            [
                "FOREIGN KEY (#keys#)",
                "REFERENCES #wrapTable( arguments.index.getTable() )# (#references#)",
                "ON UPDATE #uCase( arguments.index.getOnUpdateAction() )#",
                "ON DELETE #uCase( arguments.index.getOnDeleteAction() )#"
            ],
            " "
        );
    }

    /*=====  End of Index Types  ======*/

    /*===================================
    =               Views               =
    ===================================*/

    function compileCreateView( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            var query = commandParameters[ "query" ];
            return "CREATE VIEW #wrapTable( blueprint.getTable() )# AS #compileSelect( query )#";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /*=====  End of Views  ======*/

}
