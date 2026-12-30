component extends="qb.models.Grammars.BaseGrammar" singleton {

    variables.identifierFold = "upper";

    public string function compileWhereInBulkValues( required string sqlType ) {
        return "SELECT ""VALUE"" FROM JSON_TABLE(?, '$[*]' COLUMNS(""VALUE"" #arguments.sqlType# PATH '$')) ""QB_BULK_VALUES""";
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
                return "VARCHAR2(4000)";
            case "TINYINT":
            case "SMALLINT":
            case "INTEGER":
                return "NUMBER";
            case "BIGINT":
                return "NUMBER(19, 0)";
            case "DECIMAL":
            case "NUMERIC":
            case "BIT":
            case "BOOLEAN":
                return "NUMBER";
            default:
                return normalizedType;
        }
    }

    public string function compileJsonScalar( required struct jsonPath ) {
        return "JSON_VALUE(#wrapJsonColumn( arguments.jsonPath )#, '#buildJsonPath( arguments.jsonPath.path )#')";
    }

    public string function compileJsonContains( required struct jsonPath ) {
        return "JSON_EXISTS(#wrapJsonColumn( arguments.jsonPath )#, '#buildJsonPath( arguments.jsonPath.path )#[*]?(@ == $value)' PASSING ? AS ""value"")";
    }

    public any function prepareJsonContainsBinding( any value ) {
        if ( isNull( arguments.value ) ) {
            return {
                "value": "",
                "null": true,
                "cfsqltype": "NUMERIC",
                "sqltype": "NUMERIC"
            };
        }
        return super.prepareJsonContainsBinding( arguments.value );
    }

    public string function compileJsonExists( required struct jsonPath ) {
        return "JSON_EXISTS(#wrapJsonColumn( arguments.jsonPath )#, '#buildJsonPath( arguments.jsonPath.path )#')";
    }

    public string function compileJsonLength( required struct jsonPath ) {
        return "JSON_VALUE(#wrapJsonColumn( arguments.jsonPath )#, '#buildJsonPath( arguments.jsonPath.path )#.size()' RETURNING NUMBER)";
    }

    /**
     * Creates a new Oracle Query Grammar.
     *
     * @utils A collection of query utilities. Default: qb.models.Query.QueryUtils
     *
     * @return qb.models.Grammars.OracleGrammar
     */
    public OracleGrammar function init( qb.models.Query.QueryUtils utils ) {
        super.init( argumentCollection = arguments );

        variables.tableAliasOperator = " ";

        return this;
    }

    /**
     * Runs a query through `queryExecute`.
     * This function exists so that platform-specific grammars can override it if needed.
     *
     * @sql The sql string to execute.
     * @bindings The bindings to apply to the query.
     * @options Any options to pass to `queryExecute`. Default: {}.
     *
     * @return any
     */
    public any function runQuery( sql, bindings, options ) {
        var result = super.runQuery( argumentCollection = arguments );
        if (
            isQuery( result ) &&
            findNoCase( "SELECT * FROM (SELECT results.*, ROWNUM AS ""QB_RN"" FROM (", arguments.sql ) > 0
        ) {
            return utils.queryRemoveColumns( result, "QB_RN" );
        }
        return result;
    }

    /**
     * Compile a Builder's query into a sql string.
     *
     * @query The Builder instance.
     *
     * @return string
     */
    public string function compileSelect( required QueryBuilder query ) {
        var sql = super.compileSelect( argumentCollection = arguments );
        sql = compileOracleLimitAndOffset( query, sql );
        return compileOracleLockType( query, sql );
    }

    private string function orderByRandom() {
        return "DBMS_RANDOM.VALUE";
    }

    /**
     * Compiles the table portion of a sql statement.
     *
     * @query The Builder instance.
     * @from The selected table.
     *
     * @return string
     */
    private string function compileTableName( required QueryBuilder query, required any tableName ) {
        if ( isNull( arguments.tableName ) || ( isSimpleValue( arguments.tableName ) && !len( arguments.tableName ) ) ) {
            return "FROM DUAL";
        }

        return "FROM " & wrapQueryTable( arguments.query );
    }

    /**
     * Compiles the lock portion of a sql statement.
     *
     * @query The Builder instance.
     * @lockType The lock type to compile.
     *
     * @return string
     */
    private string function compileLockType( required query, required string lockType ) {
        switch ( arguments.lockType ) {
            case "update":
                return "FOR UPDATE";
            case "updateSkipLocked":
                return "FOR UPDATE SKIP LOCKED";
            default:
                return ""; // Oracle grammar adds the other lock types as an additional statement before the select statement.
        }
    }

    /**
     * Compiles the lock portion of a sql statement.
     *
     * @query The Builder instance.
     * @lockType The lock type to compile.
     *
     * @return string
     */
    private string function compileOracleLockType( required query, required string sql ) {
        switch ( arguments.query.getLockType() ) {
            case "shared":
                return "LOCK TABLE #wrapTable( arguments.query.getTableName() )# IN SHARE MODE NOWAIT; #arguments.sql#";
            case "custom":
                return "LOCK TABLE #wrapTable( arguments.query.getTableName() )# IN #arguments.query.getLockValue()# MODE NOWAIT; #arguments.sql#";
            case "none":
            case "nolock":
            default:
                return arguments.sql;
        }
    }

    /**
     * Compiles the Common Table Expressions (CTEs).
     *
     * @query The Builder instance.
     * @columns The selected columns.
     *
     * @return string
     */
    private string function compileCommonTables( required query, required array commonTables ) {
        return getCommonTableExpressionSQL(
            query = arguments.query,
            commonTables = arguments.commonTables,
            supportsRecursiveKeyword = false
        );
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
        if ( !query.getReturning().isEmpty() ) {
            throw( type = "UnsupportedOperation", message = "This grammar does not support a RETURNING clause" );
        }

        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.query.getShouldWrapValues() );
            }

            var multiple = arguments.values.len() > 1;

            var wrappedColumns = [];
            for ( var column in arguments.columns ) {
                wrappedColumns.append( wrapColumn( column.formatted ) );
            }
            var columnsString = wrappedColumns.toList( ", " );

            var placeholderRows = [];
            for ( var valueArray in arguments.values ) {
                var placeholders = [];
                for ( var item in valueArray ) {
                    placeholders.append( getUtils().isExpression( item ) ? item.getSQL() : "?" );
                }
                placeholderRows.append(
                    "INTO #wrapTable( query.getTableName() )# (#columnsString#) VALUES (" &
                    placeholders.toList( ", " ) &
                    ")"
                );
            }
            var placeholderString = placeholderRows.toList( " " );
            return trim( "INSERT#multiple ? " ALL" : ""# #placeholderString##multiple ? " SELECT 1 FROM dual" : ""#" );
        } finally {
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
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
        if ( !arguments.query.getOrders().isEmpty() || !isNull( arguments.query.getOffsetValue() ) ) {
            throw(
                type = "UnsupportedOperation",
                message = "Oracle does not support direct ORDER BY or OFFSET clauses on UPDATE statements."
            );
        }
        if ( !query.getCommonTables().isEmpty() ) {
            throw(
                type = "UnsupportedOperation",
                message = "This grammar does not support UPDATE statements with Common Table Expressions."
            );
        }
        if ( !query.getJoins().isEmpty() ) {
            throw(
                type = "UnsupportedOperation",
                message = "This grammar does not support UPDATEs with JOINs. Use a subselect to update the necessary values instead."
            );
        }
        return super.compileUpdate( argumentCollection = arguments );
    }

    public string function compileDelete( required QueryBuilder query ) {
        if (
            !arguments.query.getOrders().isEmpty() ||
            !isNull( arguments.query.getLimitValue() ) ||
            !isNull( arguments.query.getOffsetValue() )
        ) {
            throw(
                type = "UnsupportedOperation",
                message = "Oracle does not support direct ORDER BY, LIMIT, or OFFSET clauses on DELETE statements."
            );
        }
        return super.compileDelete( arguments.query );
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
        if ( !isBoolean( arguments.deleteUnmatched ) || arguments.deleteUnmatched ) {
            throw( type = "UnsupportedOperation", message = "This grammar does not support DELETE in a upsert clause" );
        }

        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.qb.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.qb.getShouldWrapValues() );
            }

            var wrappedInsertColumns = [];
            var wrappedSourceColumns = [];
            for ( var column in arguments.insertColumns ) {
                wrappedInsertColumns.append( wrapColumn( column.formatted ) );
                wrappedSourceColumns.append(
                    wrapColumn( { "type": "simple", "value": "QB_SRC.#column.formatted.value#" } )
                );
            }
            var columnsString = wrappedInsertColumns.toList( ", " );
            var valuesString = wrappedSourceColumns.toList( ", " );

            var placeholderString = "";
            if ( !isNull( arguments.source ) ) {
                placeholderString = compileSelect( arguments.source );
            } else {
                var placeholderRows = [];
                for ( var valueArray in arguments.values ) {
                    var placeholders = [];
                    for ( var item in valueArray ) {
                        placeholders.append( getUtils().isExpression( item ) ? item.getSQL() : "?" );
                    }
                    placeholderRows.append( "SELECT " & placeholders.toList( ", " ) & " FROM dual" );
                }
                placeholderString = placeholderRows.toList( " UNION ALL " );
            }

            var constraintString = compileUpsertTargetConstraint( arguments.target, arguments.matchNulls );

            var updateList = "";
            if ( isArray( arguments.updates ) ) {
                var updateAssignments = [];
                for ( var column in arguments.updates ) {
                    updateAssignments.append(
                        "#wrapColumn( column.formatted )# = #wrapColumn( { "type": "simple", "value": "qb_src.#column.formatted.value#" } )#"
                    );
                }
                updateList = updateAssignments.toList( ", " );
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
                updateList = updateAssignments.toList( ", " );
            }
            var updateStatement = updateList == "" ? "" : " WHEN MATCHED THEN UPDATE SET #updateList#";

            return "MERGE INTO #wrapTable( arguments.qb.getTableName() )# ""QB_TARGET"" USING (#placeholderString#) ""QB_SRC"" ON #constraintString##updateStatement# WHEN NOT MATCHED THEN INSERT (#columnsString#) VALUES (#valuesString#)";
        } finally {
            if ( !isNull( arguments.qb.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /**
     * Since Oracle doesn't know how to do a simple limit of offset without subquerys
     * add a subquery around the compiled value for the limit and the offset.
     *
     * @query The Builder instance.
     * @sql The generated sql string.
     *
     * @return string
     */
    private string function compileOracleLimitAndOffset( required QueryBuilder query, required string sql ) {
        var limitAndOffset = [];
        if ( !isNull( query.getOffsetValue() ) ) {
            limitAndOffset.append( """QB_RN"" > #query.getOffsetValue()#" );
        }

        if ( !isNull( query.getLimitValue() ) ) {
            var offset = isNull( query.getOffsetValue() ) ? 0 : query.getOffsetValue();
            limitAndOffset.append( """QB_RN"" <= #offset + query.getLimitValue()#" );
        }

        if ( limitAndOffset.isEmpty() ) {
            return sql;
        }

        return "SELECT * FROM (SELECT results.*, ROWNUM AS ""QB_RN"" FROM (#sql#) results ) WHERE #limitAndOffset.toList( " AND " )#";
    }

    /**
     * Compiles the limit portion of a sql statement.
     * Overridden here because Oracle needs to wrap the entire sql statement instead.
     *
     * @query The Builder instance.
     * @limitValue The limit clauses.
     *
     * @return string
     */
    private string function compileLimitValue( required QueryBuilder query, limitValue ) {
        return "";
    }

    /**
     * Compiles the offset portion of a sql statement.
     * Overridden here because Oracle needs to wrap the entire sql statement instead.
     *
     * @query The Builder instance.
     * @offsetValue The offset value.
     *
     * @return string
     */
    private string function compileOffsetValue( required QueryBuilder query, offsetValue ) {
        return "";
    }

    /**
     * Parses and wraps a value from the Builder for use in a sql statement.
     *
     * @table The value to parse and wrap.
     *
     * @return string
     */
    function wrapValue( required any value ) {
        if ( !getShouldWrapValues() ) {
            return arguments.value;
        }

        if ( len( arguments.value ) == 0 || arguments.value == "*" ) {
            return arguments.value;
        }

        var normalizedValue = toString( arguments.value );
        if ( variables.nativeIdentifiers ) {
            if ( !findOneOf( """'`[]", normalizedValue ) ) {
                return """#uCase( normalizedValue )#""";
            }
            normalizedValue = variables.identifierParser.resolve( normalizedValue, variables.identifierFold );
        } else if ( len( normalizedValue ) >= 2 && left( normalizedValue, 1 ) == """" && right( normalizedValue, 1 ) == """" ) {
            normalizedValue = mid( normalizedValue, 2, len( normalizedValue ) - 2 );
        } else {
            normalizedValue = uCase( normalizedValue );
        }
        normalizedValue = replace( normalizedValue, """", """""", "all" );
        return """#normalizedValue#""";
    }

    function compileCreateColumn( column, blueprint ) {
        if ( utils.isExpression( column ) ) {
            return column.getSql();
        }

        try {
            if ( !column.isColumn() ) {
                throw( message = "Not a Column" );
            }
        } catch ( any e ) {
            // exception happens when isColumn returns false or is not a method on the column object
            throw(
                type = "InvalidColumn",
                message = "Recieved a TableIndex instead of a Column when trying to create a Column.",
                detail = "Did you maybe try to add a column and a constraint in an ALTER clause at the same time? Split those up in to separate addColumn and addConstraint commands."
            );
        }

        // Oracle: Default value must come before column constraints
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            var values = [
                wrapColumn( { "type": "simple", "value": column.getName() } ),
                generateType( column, blueprint ),
                modifyUnsigned( column ),
                generateComputed( column ),
                generateAutoIncrement( column, blueprint ),
                generateDefault( column ),
                generateNullConstraint( column ),
                generateUniqueConstraint( column, blueprint ),
                generateComment( column, blueprint )
            ];

            return concatenate( values );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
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

    function compileAddColumn( blueprint, commandParameters ) {
        var originalIndexes = blueprint.getIndexes();
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            blueprint.setIndexes( [] );

            var body = concatenate( [ compileCreateColumn( commandParameters.column, blueprint ) ], ", " );

            for ( var index in blueprint.getIndexes() ) {
                blueprint.addConstraint( index );
            }

            return concatenate( [
                "ALTER TABLE",
                wrapTable( blueprint.getTable() ),
                "ADD",
                body
            ] );
        } finally {
            blueprint.setIndexes( originalIndexes );
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileModifyColumn( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return concatenate( [
                "ALTER TABLE",
                wrapTable( blueprint.getTable() ),
                "MODIFY",
                "(" & compileCreateColumn( commandParameters.to, blueprint ) & ")"
            ] );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileRenameConstraint( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return concatenate( [
                "ALTER TABLE",
                wrapTable( blueprint.getTable() ),
                "RENAME CONSTRAINT",
                wrapColumn( { "type": "simple", "value": commandParameters.from } ),
                "TO",
                wrapColumn( { "type": "simple", "value": commandParameters.to } )
            ] );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileDropConstraint( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return "ALTER TABLE #wrapTable( blueprint.getTable() )# DROP CONSTRAINT #wrapValue( commandParameters.name )#";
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

            return "ALTER TABLE #wrapTable( blueprint.getTable() )# DROP CONSTRAINT #wrapValue( commandParameters.name )#";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function generateIfExists( blueprint ) {
        return "";
    }

    function generateNullConstraint( column ) {
        return ( column.getIsNullable() || column.getComputedType() != "none" ) ? "" : "NOT NULL";
    }

    function modifyUnsigned( column ) {
        return "";
    }

    function generateComputed( column ) {
        if ( column.getComputedType() == "none" ) {
            return "";
        }

        return "GENERATED ALWAYS AS (#column.getComputedDefinition()#)" & (
            column.getComputedType() == "virtual" ? " VIRTUAL" : ""
        );
    }

    /** Creation and cleanup must refer to the same sequence and trigger. */
    private string function autoIncrementName( required string table, required string prefix ) {
        var objectName = "";
        if ( variables.nativeIdentifiers ) {
            var name = getIdentifierParser().lastPart( arguments.table );
            objectName = arguments.prefix & prepareSchemaIdentifierForLookup( name );
            if ( getIdentifierParser().isDelimited( name ) ) {
                objectName = quoteCatalogIdentifier( objectName );
            }
        } else {
            objectName = arguments.prefix & uCase( listLast( arguments.table, "." ) );
        }
        return qualifyObjectNameForTable( arguments.table, objectName );
    }

    function generateAutoIncrement( column, blueprint ) {
        if ( !column.getAutoIncrement() ) {
            return "";
        }

        var qualifiedTable = variables.nativeIdentifiers ? blueprint.getTable() : uCase( blueprint.getTable() );
        var columnName = variables.nativeIdentifiers ? column.getName() : uCase( column.getName() );
        var qualifiedSequenceName = autoIncrementName( qualifiedTable, "SEQ_" );
        var qualifiedTriggerName = autoIncrementName( qualifiedTable, "TRG_" );
        blueprint.addCommand( "raw", { "sql": "CREATE SEQUENCE #wrapTable( qualifiedSequenceName )#" } );
        blueprint.addCommand(
            "raw",
            {
                "sql": "CREATE OR REPLACE TRIGGER #wrapTable( qualifiedTriggerName )# BEFORE INSERT ON #wrapTable( qualifiedTable )# FOR EACH ROW WHEN (NEW.#wrapColumn( { "type": "simple", "value": columnName } )# IS NULL) BEGIN SELECT #wrapTable( qualifiedSequenceName )#.NEXTVAL INTO ::NEW.#wrapColumn( { "type": "simple", "value": columnName } )# FROM dual; END"
            }
        );
        return "";
    }

    function generateUniqueConstraint( column, blueprint ) {
        if ( column.getIsUnique() ) {
            blueprint.unique( [ column.getName() ] );
        }
        return "";
    }

    function generateComment( column, blueprint ) {
        if ( column.getCommentValue() != "" ) {
            blueprint.addCommand( "addComment", { table: blueprint.getTable(), column: column } );
        }
        return "";
    }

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

    function typeBigInteger( column ) {
        var precision = isNull( column.getPrecision() ) ? 19 : column.getPrecision();
        return "NUMBER(#precision#, 0)";
    }

    function typeBit( column ) {
        return "RAW";
    }

    function typeBoolean( column ) {
        return "NUMBER(1, 0)";
    }

    public string function getBooleanSqlType() {
        return "NUMERIC";
    }

    function typeDatetime( column ) {
        return typeTimestamp( column );
    }

    function typeDatetimeTz( column ) {
        return typeTimestampTz( column );
    }

    function typeDecimal( column ) {
        return "FLOAT";
    }

    function typeEnum( column ) {
        blueprint.appendIndex(
            type = "check",
            name = blueprint.generateIndexName( "enum", column.getName() ),
            columns = column
        );
        return "VARCHAR2(255)";
    }

    function typeFloat( column ) {
        return "FLOAT";
    }

    function typeInteger( column ) {
        var precision = isNull( column.getPrecision() ) ? 10 : column.getPrecision();
        return "NUMBER(#precision#, 0)";
    }

    function typeJson( column ) {
        return "CLOB";
    }

    function typeJsonb( column ) {
        return "CLOB";
    }

    function typeLineString( column ) {
        return "SDO_GEOMETRY";
    }

    function typeLongText( column ) {
        return "CLOB";
    }

    function typeUnicodeLongText( column ) {
        return "NCLOB";
    }

    function typeMediumInteger( column ) {
        var precision = isNull( column.getPrecision() ) ? 7 : column.getPrecision();
        return "NUMBER(#precision#, 0)";
    }

    function typeMediumText( column ) {
        return "CLOB";
    }

    function typeMoney( column ) {
        return "NUMBER(19, 4)";
    }

    function typeSmallMoney( column ) {
        return "NUMBER(10, 4)";
    }

    function typePoint( column ) {
        return "SDO_GEOMETRY";
    }

    function typePolygon( column ) {
        return "SDO_GEOMETRY";
    }

    function typeSmallInteger( column ) {
        var precision = isNull( column.getPrecision() ) ? 5 : column.getPrecision();
        return "NUMBER(#precision#, 0)";
    }

    function typeString( column ) {
        return "VARCHAR2(#column.getLength()#)";
    }

    function typeUnicodeString( column ) {
        return "NVARCHAR2(#column.getLength()#)";
    }

    function typeText( column ) {
        return "CLOB";
    }

    function typeUnicodeText( column ) {
        return "NCLOB";
    }

    function typeTime( column ) {
        return typeTimestamp( column );
    }

    function typeTimeTz( column ) {
        return typeTimestampTz( column );
    }

    function typeTimestamp( column ) {
        return "TIMESTAMP#isNull( column.getPrecision() ) ? "" : "(#column.getPrecision()#)"#";
    }

    function typeTimestampTz( column ) {
        return "TIMESTAMP WITH TIME ZONE";
    }

    function typeTinyInteger( column ) {
        var precision = isNull( column.getPrecision() ) ? 3 : column.getPrecision();
        return "NUMBER(#precision#, 0)";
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
                "CONSTRAINT #wrapValue( arguments.index.getName() )#",
                "FOREIGN KEY (#keys#)",
                "REFERENCES #wrapTable( arguments.index.getTable() )# (#references#)",
                "ON DELETE #uCase( arguments.index.getOnDeleteAction() )#"
            ],
            " "
        );
    }

    function indexBasic( index, blueprint ) {
        blueprint.addCommand( "addIndex", { index: arguments.index, table: blueprint.getTable() } );
        return "";
    }

    public string function prepareSchemaIdentifierForLookup( required string identifier ) {
        if ( variables.nativeIdentifiers ) {
            return super.prepareSchemaIdentifierForLookup( arguments.identifier );
        }
        var normalizedIdentifier = trim( arguments.identifier );
        if (
            len( normalizedIdentifier ) >= 2 &&
            left( normalizedIdentifier, 1 ) == """" &&
            right( normalizedIdentifier, 1 ) == """"
        ) {
            return mid( normalizedIdentifier, 2, len( normalizedIdentifier ) - 2 );
        }
        return uCase( normalizedIdentifier );
    }

    function compileTableExists( tableName, schemaName = "" ) {
        var sql = "SELECT 1 FROM #wrapCatalogTable( "all_tables" )# WHERE #wrapColumn( { "type": "simple", "value": "table_name" } )# = ?";
        if ( schemaName != "" ) {
            sql &= " AND #wrapColumn( { "type": "simple", "value": "owner" } )# = ?";
        }
        return sql;
    }

    function compileColumnExists( table, column, schema = "" ) {
        var sql = "SELECT 1 FROM #wrapCatalogTable( "all_tab_columns" )# WHERE #wrapColumn( { "type": "simple", "value": "table_name" } )# = ? AND #wrapColumn( { "type": "simple", "value": "column_name" } )# = ?";
        if ( schema != "" ) {
            sql &= " AND #wrapColumn( { "type": "simple", "value": "owner" } )# = ?";
        }
        return sql;
    }

    function compileDrop( required blueprint ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            var statements = [ "DROP TABLE #wrapTable( arguments.blueprint.getTable() )#" ];

            var qualifiedSequenceName = wrapTable( autoIncrementName( arguments.blueprint.getTable(), "SEQ_" ) );
            statements.append(
                "BEGIN EXECUTE IMMEDIATE 'DROP SEQUENCE #replace(
                    qualifiedSequenceName,
                    "'",
                    "''",
                    "all"
                )#'; EXCEPTION WHEN OTHERS THEN IF SQLCODE != -2289 THEN RAISE; END IF; END;"
            );

            var qualifiedTriggerName = wrapTable( autoIncrementName( arguments.blueprint.getTable(), "TRG_" ) );
            statements.append(
                "BEGIN EXECUTE IMMEDIATE 'DROP TRIGGER #replace(
                    qualifiedTriggerName,
                    "'",
                    "''",
                    "all"
                )#'; EXCEPTION WHEN OTHERS THEN IF SQLCODE != -4080 THEN RAISE; END IF; END;"
            );

            return statements;
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileDropAllObjects( required struct options, string schema = "", SchemaBuilder sb ) {
        var tableCatalog = "user_tables";
        var sequenceCatalog = "user_sequences";
        var tablePredicate = "";
        var sequencePredicate = "";
        var qualifiedPrefix = "";
        if ( arguments.schema != "" ) {
            var schemaLookup = prepareSchemaIdentifierForLookup( arguments.schema );
            var escapedSchemaLookup = replace( schemaLookup, "'", "''", "all" );
            tableCatalog = "all_tables";
            sequenceCatalog = "all_sequences";
            tablePredicate = " WHERE owner = '#escapedSchemaLookup#'";
            sequencePredicate = " WHERE sequence_owner = '#escapedSchemaLookup#'";
            qualifiedPrefix = replace(
                variables.nativeIdentifiers ? quoteCatalogIdentifier( schemaLookup ) : wrapValue( schemaLookup ),
                "'",
                "''",
                "all"
            ) & ".";
        }

        return [
            "BEGIN
            FOR c IN (SELECT table_name FROM #tableCatalog##tablePredicate#) LOOP
            EXECUTE IMMEDIATE ('DROP TABLE #qualifiedPrefix#""' || REPLACE(c.table_name, '""', '""""') || '"" CASCADE CONSTRAINTS');
            END LOOP;
            FOR s IN (SELECT sequence_name FROM #sequenceCatalog##sequencePredicate#) LOOP
            EXECUTE IMMEDIATE ('DROP SEQUENCE #qualifiedPrefix#""' || REPLACE(s.sequence_name, '""', '""""') || '""');
            END LOOP;
            END;"
        ];
    }

}
