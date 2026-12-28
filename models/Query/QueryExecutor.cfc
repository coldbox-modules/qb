/**
 * Coordinates isolated query execution, formatting, and query state snapshots
 * without retaining builder state between calls.
 */
component {

    /**
     * Executes a select and applies the builder's return format.
     */
    public any function run( required QueryBuilder builder, required string sql, struct options = {} ) {
        var q = arguments.builder.runQuery( sql = arguments.sql, options = arguments.options );

        if ( isNull( q ) ) {
            if ( arguments.builder.isPretending() ) {
                return applyReturnFormat( arguments.builder, queryNew( "" ) );
            }
            return;
        }

        if ( isQuery( q ) || isArray( q ) ) {
            return applyReturnFormat( arguments.builder, q );
        }

        if ( !q.keyExists( "result" ) || !q.keyExists( "query" ) ) {
            return applyReturnFormat( arguments.builder, q );
        }

        return { result: q.result, query: applyReturnFormat( arguments.builder, q.query ) };
    }

    /**
     * Runs a query through the configured grammar.
     */
    public any function runQuery(
        required QueryBuilder builder,
        required string sql,
        struct options = {},
        string returnObject = "query",
        struct bindingsDefinition = { provided: false }
    ) {
        var queryOptions = {};
        var queryBuilder = arguments.builder;
        structAppend( queryOptions, arguments.builder.getDefaultOptions(), true );
        structAppend( queryOptions, arguments.options, true );
        if ( queryOptions.keyExists( "returntype" ) ) {
            arguments.builder.getQueryValidator().validateQueryExecuteOptions( queryOptions );
        }

        var aggregateBindingExclusions = arguments.builder.getAggregate().isEmpty()
         ? []
         : ( arguments.builder.getUnions().isEmpty() ? [ "select", "orderBy" ] : [ "orderBy" ] );
        var queryBindings = arguments.bindingsDefinition.provided
         ? arguments.bindingsDefinition.value
         : arguments.builder.getBindings( except = aggregateBindingExclusions );

        var result = arguments.builder
            .getGrammar()
            .runQuery(
                sql = arguments.builder
                    .getSqlCommenter()
                    .appendSqlComments(
                        sql = arguments.sql,
                        datasource = queryOptions.keyExists( "datasource" ) && !isNull( queryOptions.datasource ) ? queryOptions.datasource : javacast(
                            "null",
                            ""
                        ),
                        bindings = queryBindings
                    ),
                bindings = queryBindings,
                options = queryOptions,
                returnObject = arguments.returnObject,
                pretend = arguments.builder.isPretending(),
                postProcessHook = function( data ) {
                    if ( queryBuilder.getCollectQueryLog() ) {
                        queryBuilder.getQueryLog().append( data );
                    }
                }
            );

        if ( !isNull( result ) ) {
            return result;
        }
    }

    /**
     * Copies a builder for an internal operation and propagates pretend mode.
     */
    public QueryBuilder function prepareInternalExecutionBuilder(
        required QueryBuilder builder,
        required QueryBuilder query
    ) {
        if ( arguments.builder.isPretending() ) {
            arguments.query.pretend();
        }
        return arguments.query;
    }

    /**
     * Clones query state without copying lazily instantiated collaborators.
     * Attachments, internal execution copies and alias rewrites may share read-only state.
     */
    public QueryBuilder function cloneBuilder(
        required QueryBuilder builder,
        boolean includeWheres = true,
        boolean includeOrders = true,
        boolean shareAttachedQueries = false
    ) {
        var clonedQuery = arguments.builder.newQuery();
        copyQueryState(
            arguments.builder,
            clonedQuery,
            arguments.includeWheres,
            arguments.includeOrders,
            arguments.shareAttachedQueries
        );
        if ( arguments.builder.isPretending() ) {
            clonedQuery.pretend();
        }
        return clonedQuery;
    }

    /**
     * Clones the child and hoists statement-level CTEs. Previously attached descendants
     * are shared so each new level copies only one builder in a chain of subqueries.
     * Treat bindings, clause definitions and nested builders reached through raw getters
     * as read-only. Public clone operations still make independent deep copies.
     */
    public QueryBuilder function snapshotBuilder( required QueryBuilder owner, required any builder ) {
        if (
            !isInstanceOf( arguments.builder, "qb.models.Query.QueryBuilder" ) &&
            isStruct( arguments.builder ) &&
            structKeyExists( arguments.builder, "retrieveQuery" )
        ) {
            arguments.builder = arguments.builder.retrieveQuery();
        }
        var snapshot = cloneBuilder( builder = arguments.builder, shareAttachedQueries = true ).markAttachedSnapshot();
        var hoistTarget = arguments.owner.isJoin() ? arguments.owner.getJoiningQuery() : arguments.owner;
        hoistNestedCommonTables( snapshot, hoistTarget );
        return snapshot;
    }

    /**
     * Captures SQL and isolated bindings for an immediately compiled subquery.
     * CTE hoisting and explicit wrapping policies retain the original clone path.
     */
    public struct function compileSubquery( required QueryBuilder owner, required any builder ) {
        if (
            !isInstanceOf( arguments.builder, "qb.models.Query.QueryBuilder" ) &&
            isStruct( arguments.builder ) &&
            structKeyExists( arguments.builder, "retrieveQuery" )
        ) {
            arguments.builder = arguments.builder.retrieveQuery();
        }
        if ( !arguments.builder.getCommonTables().isEmpty() || !isNull( arguments.builder.getShouldWrapValues() ) ) {
            var snapshot = snapshotBuilder( arguments.owner, arguments.builder );
            return { sql: snapshot.toSQL(), bindings: cloneQueryStateValue( snapshot, snapshot.getBindings() ) };
        }
        var sql = arguments.builder.toSQL();
        return { sql: sql, bindings: cloneQueryStateValue( arguments.builder, arguments.builder.getBindings() ) };
    }

    /**
     * Attaches caller-owned input as SQL text with isolated bindings.
     */
    public QueryBuilder function attachDerivedTable(
        required QueryBuilder owner,
        required any builder,
        required string alias
    ) {
        return attachCompiledDerivedTable(
            arguments.owner,
            compileSubquery( arguments.owner, arguments.builder ),
            arguments.alias
        );
    }

    /**
     * Attaches an already isolated, internally owned snapshot as a derived table.
     * Callers must not pass a builder that remains mutable outside this operation.
     */
    public QueryBuilder function attachDerivedTableSnapshot(
        required QueryBuilder owner,
        required QueryBuilder snapshot,
        required string alias
    ) {
        hoistNestedCommonTables( arguments.snapshot, arguments.owner );
        return attachCompiledDerivedTable(
            arguments.owner,
            { sql: arguments.snapshot.toSQL(), bindings: arguments.snapshot.getBindings() },
            arguments.alias
        );
    }

    private QueryBuilder function attachCompiledDerivedTable(
        required QueryBuilder owner,
        required struct compiled,
        required string alias
    ) {
        arguments.owner.fromRaw(
            arguments.owner.getGrammar().wrapTable( "(#arguments.compiled.sql#) AS #arguments.alias#" )
        );
        arguments.owner.setAlias( arguments.alias );
        arguments.owner.setGrammarCompiledFrom( true );
        arguments.owner.addPreparedBindings( arguments.compiled.bindings, "from" );
        return arguments.owner;
    }

    /**
     * Captures the part of a builder changed while attaching nested CTEs.
     */
    public struct function captureCommonTableState( required QueryBuilder builder ) {
        return {
            commonTableCount: arguments.builder.getCommonTables().len(),
            commonTableBindingCount: arguments.builder.getRawBindings().commonTables.len()
        };
    }

    /**
     * Restores statement-level CTE state after a failed nested operation.
     */
    public void function restoreCommonTableState( required QueryBuilder builder, required struct state ) {
        arguments.builder.setCommonTables(
            arguments.state.commonTableCount == 0
             ? []
             : arguments.builder.getCommonTables().slice( 1, arguments.state.commonTableCount )
        );
        arguments.builder.getRawBindings().commonTables = arguments.state.commonTableBindingCount == 0
         ? []
         : arguments.builder.getRawBindings().commonTables.slice( 1, arguments.state.commonTableBindingCount );
    }

    /**
     * Moves SQL Server CTEs from an embedded query to its containing statement.
     */
    public QueryBuilder function hoistNestedCommonTables( required QueryBuilder source, required QueryBuilder target ) {
        if (
            arguments.source.getCommonTables().isEmpty() ||
            !isInstanceOf( arguments.target.getGrammar().getResolvedGrammar(), "qb.models.Grammars.SqlServerGrammar" )
        ) {
            return arguments.source;
        }

        var targetCommonTables = arguments.target.getCommonTables();
        targetCommonTables.append( arguments.source.getCommonTables(), true );
        arguments.target.setCommonTables( targetCommonTables );
        arguments.target.addPreparedBindings( arguments.source.getRawBindings().commonTables, "commonTables" );

        arguments.source.setCommonTables( [] );
        arguments.source.getRawBindings().commonTables = [];
        return arguments.source;
    }

    /**
     * Runs a callback with temporary selected columns and restores them.
     */
    public any function withColumns( required QueryBuilder builder, required any columns, required any callback ) {
        var originalColumns = [ { "type": "simple", "value": "*" } ];
        var shouldRestoreColumns = arguments.builder.getUnions().isEmpty();
        if ( shouldRestoreColumns ) {
            originalColumns = arguments.builder.getColumns();
            arguments.builder.select( arguments.columns );
        }
        var result = javacast( "null", "" );
        try {
            result = arguments.callback();
        } finally {
            if ( shouldRestoreColumns ) {
                arguments.builder.select( originalColumns );
            }
        }
        return result;
    }

    /**
     * Runs a callback with temporary aggregate state and restores it.
     */
    public any function withAggregate( required QueryBuilder builder, required struct aggregate, required any callback ) {
        var originalAggregate = arguments.builder.getAggregate();
        var originalOrders = arguments.builder.getOrders();
        var originalAggregateBindings = arguments.builder.getRawBindings().aggregate;
        var result = javacast( "null", "" );
        try {
            arguments.builder.setAggregate( arguments.aggregate );
            arguments.builder.setOrders( [] );
            arguments.builder.getRawBindings().aggregate = [];
            arguments.builder.addColumnBindings( [ arguments.aggregate.column ], "aggregate" );
            result = arguments.callback();
        } finally {
            arguments.builder.setAggregate( originalAggregate );
            arguments.builder.setOrders( originalOrders );
            arguments.builder.getRawBindings().aggregate = originalAggregateBindings;
        }
        return result;
    }

    private any function applyReturnFormat( required QueryBuilder builder, required any value ) {
        var formatter = arguments.builder.getReturnFormat();

        if ( isClosure( formatter ) || isCustomFunction( formatter ) ) {
            return formatter( arguments.value );
        }

        if ( structKeyExists( formatter, "format" ) ) {
            return formatter.format( arguments.value );
        }

        throw(
            type = "InvalidFormat",
            message = "The configured return formatter must be a closure or a component with a format method."
        );
    }

    /**
     * An overridden newQuery() may seed state that an empty source must clear.
     */
    private boolean function needsCopy( required any source, required any target ) {
        return !arguments.source.isEmpty() || !arguments.target.isEmpty();
    }

    /**
     * Attachment copies the clause list only. Its definitions are read-only once shared.
     */
    private array function copyClauses( required QueryBuilder source, required array clauses, boolean share = false ) {
        if ( !arguments.share ) {
            return cloneQueryStateValue( arguments.source, arguments.clauses );
        }
        var copy = [];
        for ( var clause in arguments.clauses ) {
            // A caller may still hold the IN list or a complex parameter value.
            if (
                isStruct( clause ) && (
                    structKeyExists( clause, "values" ) ||
                    ( structKeyExists( clause, "value" ) && !isNull( clause.value ) && !isSimpleValue( clause.value ) )
                )
            ) {
                copy.append( cloneQueryStateValue( arguments.source, clause, true ) );
            } else {
                copy.append( clause );
            }
        }
        return copy;
    }

    /**
     * Gives a builder its own clause definitions before they are changed in place.
     */
    public void function detachClauses( required QueryBuilder builder ) {
        arguments.builder.setColumns( cloneQueryStateValue( arguments.builder, arguments.builder.getColumns(), true ) );
        arguments.builder.setWheres( cloneQueryStateValue( arguments.builder, arguments.builder.getWheres(), true ) );
        arguments.builder.setGroups( cloneQueryStateValue( arguments.builder, arguments.builder.getGroups(), true ) );
        arguments.builder.setHavings( cloneQueryStateValue( arguments.builder, arguments.builder.getHavings(), true ) );
        arguments.builder.setUnions( cloneQueryStateValue( arguments.builder, arguments.builder.getUnions(), true ) );
        arguments.builder.setOrders( cloneQueryStateValue( arguments.builder, arguments.builder.getOrders(), true ) );
        arguments.builder.setClausesShared( false );
    }

    private void function copyQueryState(
        required QueryBuilder source,
        required QueryBuilder target,
        boolean includeWheres = true,
        boolean includeOrders = true,
        boolean shareAttachedQueries = false
    ) {
        if ( arguments.shareAttachedQueries ) {
            arguments.source.setClausesShared( true );
            arguments.target.setClausesShared( true );
        }
        arguments.target.setDistinct( arguments.source.getDistinct() );
        if ( needsCopy( arguments.source.getAggregate(), arguments.target.getAggregate() ) ) {
            arguments.target.setAggregate( cloneQueryStateValue( arguments.source, arguments.source.getAggregate() ) );
        }
        if ( needsCopy( arguments.source.getColumns(), arguments.target.getColumns() ) ) {
            arguments.target.setColumns(
                copyClauses( arguments.source, arguments.source.getColumns(), arguments.shareAttachedQueries )
            );
        }
        arguments.target.setTableName( cloneQueryStateValue( arguments.source, arguments.source.getTableName() ) );
        if ( !isNull( arguments.source.getForClause() ) ) {
            arguments.target.setForClause( cloneQueryStateValue( arguments.source, arguments.source.getForClause() ) );
        }
        arguments.target.setAlias( arguments.source.getAlias() );
        arguments.target.setLockType( arguments.source.getLockType() );
        arguments.target.setLockValue( arguments.source.getLockValue() );
        if ( needsCopy( arguments.source.getJoins(), arguments.target.getJoins() ) ) {
            var clonedJoins = [];
            for ( var join in arguments.source.getJoins() ) {
                clonedJoins.append(
                    cloneJoinClause(
                        arguments.source,
                        join,
                        arguments.target,
                        arguments.shareAttachedQueries
                    )
                );
            }
            arguments.target.setJoins( clonedJoins );
        }
        if ( arguments.includeWheres && needsCopy( arguments.source.getWheres(), arguments.target.getWheres() ) ) {
            arguments.target.setWheres(
                copyClauses( arguments.source, arguments.source.getWheres(), arguments.shareAttachedQueries )
            );
        }
        if ( needsCopy( arguments.source.getGroups(), arguments.target.getGroups() ) ) {
            arguments.target.setGroups(
                copyClauses( arguments.source, arguments.source.getGroups(), arguments.shareAttachedQueries )
            );
        }
        if ( needsCopy( arguments.source.getHavings(), arguments.target.getHavings() ) ) {
            arguments.target.setHavings(
                copyClauses( arguments.source, arguments.source.getHavings(), arguments.shareAttachedQueries )
            );
        }
        if ( needsCopy( arguments.source.getUnions(), arguments.target.getUnions() ) ) {
            arguments.target.setUnions(
                copyClauses( arguments.source, arguments.source.getUnions(), arguments.shareAttachedQueries )
            );
        }
        if ( arguments.includeOrders && needsCopy( arguments.source.getOrders(), arguments.target.getOrders() ) ) {
            arguments.target.setOrders(
                copyClauses( arguments.source, arguments.source.getOrders(), arguments.shareAttachedQueries )
            );
        }
        // Hoisted CTEs must remain independent of the source graph.
        if ( needsCopy( arguments.source.getCommonTables(), arguments.target.getCommonTables() ) ) {
            arguments.target.setCommonTables(
                cloneQueryStateValue( arguments.source, arguments.source.getCommonTables() )
            );
        }
        if ( !isNull( arguments.source.getLimitValue() ) ) {
            arguments.target.setLimitValue( arguments.source.getLimitValue() );
        }
        if ( !isNull( arguments.source.getOffsetValue() ) ) {
            arguments.target.setOffsetValue( arguments.source.getOffsetValue() );
        }
        if ( needsCopy( arguments.source.getReturning(), arguments.target.getReturning() ) ) {
            arguments.target.setReturning( cloneQueryStateValue( arguments.source, arguments.source.getReturning() ) );
        }
        if ( needsCopy( arguments.source.getUpdates(), arguments.target.getUpdates() ) ) {
            arguments.target.setUpdates( cloneQueryStateValue( arguments.source, arguments.source.getUpdates() ) );
        }
        arguments.target.setGrammarCompiledFrom( arguments.source.getGrammarCompiledFrom() );
        arguments.target.setGrammarCompiledJoin( arguments.source.getGrammarCompiledJoin() );

        var sourceBindings = arguments.source.getRawBindings();
        for ( var bindingType in sourceBindings ) {
            if (
                sourceBindings[ bindingType ].isEmpty() ||
                ( !arguments.includeWheres && bindingType == "where" ) ||
                ( !arguments.includeOrders && bindingType == "orderBy" )
            ) {
                continue;
            }
            arguments.target.addPreparedBindings(
                arguments.shareAttachedQueries && bindingType != "commonTables"
                 ? sourceBindings[ bindingType ]
                 : cloneQueryStateValue( arguments.source, sourceBindings[ bindingType ] ),
                bindingType
            );
        }
    }

    public JoinClause function cloneJoinClause(
        required QueryBuilder source,
        required JoinClause join,
        required QueryBuilder joiningQuery,
        boolean shareAttachedQueries = false
    ) {
        var clonedJoin = new qb.models.Query.JoinClause(
            arguments.joiningQuery,
            arguments.join.getType(),
            cloneQueryStateValue( arguments.source, arguments.join.getTable() ),
            arguments.join.getLateralRawExpression(),
            cloneQueryStateValue( arguments.source, arguments.join.getLateralBindings() )
        );
        copyQueryState(
            source = arguments.join,
            target = clonedJoin,
            shareAttachedQueries = arguments.shareAttachedQueries
        );
        return clonedJoin;
    }

    private any function cloneQueryStateValue(
        required QueryBuilder source,
        any value,
        boolean shareAttachedQueries = false
    ) {
        if ( isSimpleValue( arguments.value ) ) {
            return arguments.value;
        }
        if ( isNull( arguments.value ) ) {
            return javacast( "null", "" );
        }
        if ( arguments.source.getUtils().isBuilder( arguments.value ) ) {
            if ( arguments.shareAttachedQueries && arguments.value.isAttachedSnapshot() ) {
                return arguments.value;
            }
            var clonedValue = cloneBuilder( arguments.value );
            return arguments.value.isAttachedSnapshot() ? clonedValue.markAttachedSnapshot() : clonedValue;
        }
        if ( arguments.source.getUtils().isExpression( arguments.value ) ) {
            return new qb.models.Query.Expression(
                arguments.value.getSQL(),
                cloneQueryStateValue( arguments.source, arguments.value.getBindings() )
            );
        }
        if ( isObject( arguments.value ) || arguments.source.getUtils().isOpaqueValue( arguments.value ) ) {
            return arguments.value;
        }
        if ( isArray( arguments.value ) ) {
            var clonedArray = [];
            if ( !arguments.value.isEmpty() ) {
                arrayResize( clonedArray, arguments.value.len() );
            }
            for ( var i = 1; i <= arguments.value.len(); i++ ) {
                if ( !arrayIsDefined( arguments.value, i ) || isNull( arguments.value[ i ] ) ) {
                    continue;
                }
                clonedArray[ i ] = isSimpleValue( arguments.value[ i ] )
                 ? arguments.value[ i ]
                 : cloneQueryStateValue( arguments.source, arguments.value[ i ], arguments.shareAttachedQueries );
            }
            return clonedArray;
        }
        if ( isStruct( arguments.value ) ) {
            var clonedStruct = {};
            for ( var key in arguments.value ) {
                if ( isNull( arguments.value[ key ] ) ) {
                    clonedStruct[ key ] = javacast( "null", "" );
                    continue;
                }
                clonedStruct[ key ] = isSimpleValue( arguments.value[ key ] )
                 ? arguments.value[ key ]
                 : cloneQueryStateValue( arguments.source, arguments.value[ key ], arguments.shareAttachedQueries );
            }
            return clonedStruct;
        }
        return arguments.value;
    }

}
