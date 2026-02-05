function HouseholdLoadProfileSimulator()
    % Household Load Profile Simulator - Game Theory Implementation
    % Based on auction mechanisms with dual-axis pricing visualization
    
    clc; clear; close all;
    
    %% System Parameters
    params = setupParameters();
    
    %% Load Household Data
    household_data = loadHouseholdData();
    
    %% Generate Base Load Profiles with Double Peaks
    base_profiles = generateRealisticLoadProfiles(household_data, params);
    
    %% Calculate Load Profiles for Four Scenarios
    fprintf('=== Household Load Profile Analysis with Game Theory ===\n');
    fprintf('30 households with shared ESS - Game-Theoretic Auction Analysis\n\n');
    
    % Scenario 1: Without ESS (Baseline)
    profiles_no_ess = calculateProfilesWithoutESS(base_profiles, params);
    
    % Scenario 2: Sequential Auctions with ESS
    profiles_sequential = calculateProfilesSequentialAuction(base_profiles, params);
    
    % Scenario 3: Vickrey Auctions with ESS
    profiles_vickrey = calculateProfilesVickreyAuction(base_profiles, params);
    
    % Scenario 4: Game-Theoretic Auctions with ESS (Nash Equilibrium)
    profiles_gametheory = calculateProfilesGameTheoryAuction(base_profiles, params);
    
    %% Create Dual-Axis Plot with Pricing
    createDualAxisPlot(profiles_no_ess, profiles_sequential, profiles_vickrey, profiles_gametheory, params);
    
    %% Display Results
    displayResults(profiles_no_ess, profiles_sequential, profiles_vickrey, profiles_gametheory, params);
    
    %% Save Results
    saveResults(profiles_no_ess, profiles_sequential, profiles_vickrey, profiles_gametheory, params);
end

function params = setupParameters()
    % Enhanced parameters with detailed pricing structure
    params.num_households = 30;
    params.total_ess_capacity = 5.5e3; % kWh (shared capacity)
    params.time_intervals = 24; % 24 hour intervals
    params.time_step = 1; % 1 hour intervals
    
    % ESS Parameters
    params.charging_efficiency = 0.90;
    params.discharging_efficiency = 0.90;
    params.round_trip_efficiency = 0.81;
    params.ess_capacity_per_interval = params.total_ess_capacity / params.time_intervals;
    params.max_power_per_hh = 50; % kW maximum power per household
    
    % Detailed hourly pricing in $/kWh (converted to cents/kWh in plotting)
    % Based on typical US residential time-of-use rates
    params.hourly_prices = [0.08, 0.08, 0.08, 0.08, 0.08, 0.08, 0.10, 0.12, ... % Hours 1-8
                           0.15, 0.12, 0.10, 0.10, 0.12, 0.14, 0.16, 0.18, ... % Hours 9-16
                           0.22, 0.25, 0.24, 0.20, 0.16, 0.12, 0.10, 0.08]; % Hours 17-24
    
    % Game Theory Parameters
    params.nash_tolerance = 0.001;
    params.max_nash_iterations = 50;
    params.learning_rate = 0.1;
    params.strategy_bounds = [0.5, 1.5]; % Strategy multiplier bounds
    
    % Peak hours definition
    params.peak_hours = [8, 9, 17, 18, 19, 20]; % Morning and evening peaks
    params.off_peak_hours = setdiff(1:24, params.peak_hours);
    
    fprintf('Parameters initialized with detailed hourly pricing\n');
end

function household_data = loadHouseholdData()
    % Exact household data from loaddata.pdf
    household_data.avg_load = [2.32, 4.26, 4.3, 3.13, 4.76, 3.9, 4.06, 4.17, 3.8, 3.79, ...
                              4.03, 4.45, 5.71, 5.54, 4.49, 2.83, 3.775, 4.9, 4.8, 3.9, ...
                              3.836, 5.6, 4.03, 5.441, 4.23, 4.38, 3.771, 3.806, 4.738, 5.44]'; % kW
    
    household_data.max_load = [3.72, 4.57, 5.805, 4.61, 6.25, 5.73, 5.35, 5.2, 5.29, 4.94, ...
                              5.182, 5.76, 6.82, 6.21, 5.42, 3.96, 4.51, 5.67, 5.72, 4.94, ...
                              4.81, 6.3, 4.97, 6.31, 5.09, 5.21, 4.67, 4.89, 5.64, 6.23]'; % kW
    
    fprintf('Household data loaded: %d households\n', length(household_data.avg_load));
end

function base_profiles = generateRealisticLoadProfiles(household_data, params)
    % Generate load profiles with double-peak pattern
    base_profiles = zeros(params.num_households, params.time_intervals);
    
    % Double-peak hourly pattern (morning and evening peaks)
    hourly_pattern = [0.3, 0.25, 0.2, 0.15, 0.2, 0.3, 0.5, 0.8, ... % Hours 1-8 (morning rise)
                      1.0, 0.7, 0.5, 0.4, 0.45, 0.5, 0.6, 0.7, ... % Hours 9-16 (day)
                      0.9, 1.0, 0.95, 0.85, 0.7, 0.6, 0.5, 0.4]; % Hours 17-24 (evening peak)
    
    for hh = 1:params.num_households
        base_load = household_data.avg_load(hh);
        max_load = household_data.max_load(hh);
        
        % Apply hourly pattern with household variation
        daily_profile = base_load * hourly_pattern;
        variation_factor = 0.85 + 0.3 * rand();
        daily_profile = daily_profile * variation_factor;
        
        % Ensure constraints
        daily_profile = min(daily_profile, max_load * 0.95);
        daily_profile = max(daily_profile, base_load * 0.1);
        
        base_profiles(hh, :) = daily_profile;
    end
    
    fprintf('Realistic load profiles generated with double-peak pattern\n');
end

function profiles = calculateProfilesWithoutESS(base_profiles, params)
    % Baseline without ESS
    profiles.net_load = base_profiles;
    profiles.ess_charge = zeros(size(base_profiles));
    profiles.ess_discharge = zeros(size(base_profiles));
    profiles.peak_demand = max(mean(base_profiles, 1));
    profiles.total_energy = sum(base_profiles, 2) * params.time_step;
    profiles.cost = calculateTotalCost(base_profiles, params);
    
    fprintf('Without ESS: Peak demand = %.2f kW\n', profiles.peak_demand);
end

function profiles = calculateProfilesSequentialAuction(base_profiles, params)
    % Sequential auction mechanism with improved ESS operation
    profiles.net_load = base_profiles; % Initialize with base load
    profiles.ess_charge = zeros(size(base_profiles));
    profiles.ess_discharge = zeros(size(base_profiles));
    
    % Track ESS state of charge
    ess_soc = zeros(params.num_households, params.time_intervals + 1);
    ess_soc(:, 1) = 0.5; % Start at 50% SOC
    
    for t = 1:params.time_intervals
        current_price = params.hourly_prices(t);
        total_demand = sum(base_profiles(:, t));
        avg_demand = mean(base_profiles(:, t));
        
        % Sequential auction: bid in order of load magnitude
        [~, bid_order] = sort(base_profiles(:, t), 'descend');
        
        if current_price > 0.15 && avg_demand > 2.5 % High price period - discharge
            available_discharge = sum(max(0, (ess_soc(:, t) - 0.2) * params.ess_capacity_per_interval));
            target_reduction = min(available_discharge, total_demand * 0.3);
            
            for idx = 1:length(bid_order)
                hh = bid_order(idx);
                if target_reduction <= 0, break; end
                
                % FIXED: Proper min function usage for multiple values
                discharge_capacity = (ess_soc(hh, t) - 0.2) * params.ess_capacity_per_interval;
                load_limit = base_profiles(hh, t) * 0.7;
                max_hh_discharge = min([target_reduction, discharge_capacity, load_limit]);
                
                if max_hh_discharge > 0
                    profiles.ess_discharge(hh, t) = max_hh_discharge;
                    profiles.net_load(hh, t) = base_profiles(hh, t) - max_hh_discharge * params.discharging_efficiency;
                    ess_soc(hh, t+1) = ess_soc(hh, t) - max_hh_discharge / params.ess_capacity_per_interval;
                    target_reduction = target_reduction - max_hh_discharge;
                else
                    ess_soc(hh, t+1) = ess_soc(hh, t);
                end
            end
            
        elseif current_price < 0.10 && avg_demand < 2.0 % Low price period - charge
            available_charge_capacity = sum(max(0, (0.9 - ess_soc(:, t)) * params.ess_capacity_per_interval));
            target_charge = min(available_charge_capacity, params.total_ess_capacity * 0.1);
            
            for idx = 1:length(bid_order)
                hh = bid_order(idx);
                if target_charge <= 0, break; end
                
                % FIXED: Proper min function usage for multiple values
                charge_capacity = (0.9 - ess_soc(hh, t)) * params.ess_capacity_per_interval;
                power_limit = params.max_power_per_hh;
                max_hh_charge = min([target_charge, charge_capacity, power_limit]);
                
                if max_hh_charge > 0
                    profiles.ess_charge(hh, t) = max_hh_charge / params.charging_efficiency;
                    profiles.net_load(hh, t) = base_profiles(hh, t) + profiles.ess_charge(hh, t);
                    ess_soc(hh, t+1) = ess_soc(hh, t) + max_hh_charge / params.ess_capacity_per_interval;
                    target_charge = target_charge - max_hh_charge;
                else
                    ess_soc(hh, t+1) = ess_soc(hh, t);
                end
            end
        else
            ess_soc(:, t+1) = ess_soc(:, t); % No change in SOC
        end
    end
    
    profiles.peak_demand = max(mean(profiles.net_load, 1));
    profiles.total_energy = sum(profiles.net_load, 2) * params.time_step;
    profiles.cost = calculateTotalCost(profiles.net_load, params);
    
    fprintf('Sequential Auction: Peak demand = %.2f kW\n', profiles.peak_demand);
end

function profiles = calculateProfilesVickreyAuction(base_profiles, params)
    % Vickrey auction with truthful bidding - better coordination
    profiles.net_load = base_profiles;
    profiles.ess_charge = zeros(size(base_profiles));
    profiles.ess_discharge = zeros(size(base_profiles));
    
    % Track ESS state of charge
    ess_soc = zeros(params.num_households, params.time_intervals + 1);
    ess_soc(:, 1) = 0.5; % Start at 50% SOC
    
    for t = 1:params.time_intervals
        current_price = params.hourly_prices(t);
        total_demand = sum(base_profiles(:, t));
        avg_demand = mean(base_profiles(:, t));
        
        if current_price > 0.15 && avg_demand > 2.5 % High price period - discharge
            available_discharge = sum(max(0, (ess_soc(:, t) - 0.2) * params.ess_capacity_per_interval));
            target_reduction = min(available_discharge, total_demand * 0.4); % Better efficiency
            
            % Truthful bidding leads to better allocation
            for hh = 1:params.num_households
                if target_reduction <= 0, break; end
                
                % FIXED: Proper min function usage
                discharge_capacity = (ess_soc(hh, t) - 0.2) * params.ess_capacity_per_interval;
                load_limit = base_profiles(hh, t) * 0.8;
                fair_share = target_reduction / params.num_households;
                max_hh_discharge = min([fair_share, discharge_capacity, load_limit]);
                
                if max_hh_discharge > 0
                    profiles.ess_discharge(hh, t) = max_hh_discharge;
                    profiles.net_load(hh, t) = base_profiles(hh, t) - max_hh_discharge * params.discharging_efficiency;
                    ess_soc(hh, t+1) = ess_soc(hh, t) - max_hh_discharge / params.ess_capacity_per_interval;
                    target_reduction = target_reduction - max_hh_discharge;
                else
                    ess_soc(hh, t+1) = ess_soc(hh, t);
                end
            end
            
        elseif current_price < 0.10 && avg_demand < 2.0 % Low price period - charge
            available_charge_capacity = sum(max(0, (0.9 - ess_soc(:, t)) * params.ess_capacity_per_interval));
            target_charge = min(available_charge_capacity, params.total_ess_capacity * 0.15);
            
            for hh = 1:params.num_households
                if target_charge <= 0, break; end
                
                % FIXED: Proper min function usage
                charge_capacity = (0.9 - ess_soc(hh, t)) * params.ess_capacity_per_interval;
                power_limit = params.max_power_per_hh;
                fair_share = target_charge / params.num_households;
                max_hh_charge = min([fair_share, charge_capacity, power_limit]);
                
                if max_hh_charge > 0
                    profiles.ess_charge(hh, t) = max_hh_charge / params.charging_efficiency;
                    profiles.net_load(hh, t) = base_profiles(hh, t) + profiles.ess_charge(hh, t);
                    ess_soc(hh, t+1) = ess_soc(hh, t) + max_hh_charge / params.ess_capacity_per_interval;
                    target_charge = target_charge - max_hh_charge;
                else
                    ess_soc(hh, t+1) = ess_soc(hh, t);
                end
            end
        else
            ess_soc(:, t+1) = ess_soc(:, t);
        end
    end
    
    profiles.peak_demand = max(mean(profiles.net_load, 1));
    profiles.total_energy = sum(profiles.net_load, 2) * params.time_step;
    profiles.cost = calculateTotalCost(profiles.net_load, params);
    
    fprintf('Vickrey Auction: Peak demand = %.2f kW\n', profiles.peak_demand);
end

function profiles = calculateProfilesGameTheoryAuction(base_profiles, params)
    % Game-Theoretic auction with Nash Equilibrium - most efficient
    profiles.net_load = base_profiles;
    profiles.ess_charge = zeros(size(base_profiles));
    profiles.ess_discharge = zeros(size(base_profiles));
    profiles.strategies = zeros(params.num_households, params.time_intervals);
    
    % Track ESS state of charge
    ess_soc = zeros(params.num_households, params.time_intervals + 1);
    ess_soc(:, 1) = 0.5; % Start at 50% SOC
    
    for t = 1:params.time_intervals
        current_price = params.hourly_prices(t);
        total_demand = sum(base_profiles(:, t));
        avg_demand = mean(base_profiles(:, t));
        
        % Initialize strategies
        strategies = ones(params.num_households, 1);
        
        % Nash equilibrium computation
        for iter = 1:params.max_nash_iterations
            old_strategies = strategies;
            
            for hh = 1:params.num_households
                competitors = strategies;
                competitors(hh) = [];
                avg_competitor = mean(competitors);
                
                if current_price > 0.15 && avg_demand > 2.5 % High price period
                    % Strategic discharge decision
                    discharge_capacity = (ess_soc(hh, t) - 0.2) * params.ess_capacity_per_interval;
                    load_limit = base_profiles(hh, t) * 0.9;
                    max_discharge = min([discharge_capacity, load_limit]);
                    
                    if max_discharge > 0
                        % Best response: discharge more when competitors discharge less
                        optimal_strategy = 1.2 - 0.3 * avg_competitor;
                        optimal_strategy = max(0.5, min(1.5, optimal_strategy));
                        
                        discharge_amount = max_discharge * optimal_strategy;
                        profiles.ess_discharge(hh, t) = discharge_amount;
                        profiles.net_load(hh, t) = base_profiles(hh, t) - discharge_amount * params.discharging_efficiency;
                        
                        strategies(hh) = optimal_strategy;
                    end
                    
                elseif current_price < 0.10 && avg_demand < 2.0 % Low price period
                    % Strategic charging decision
                    charge_capacity = (0.9 - ess_soc(hh, t)) * params.ess_capacity_per_interval;
                    power_limit = params.max_power_per_hh;
                    max_charge = min([charge_capacity, power_limit]);
                    
                    if max_charge > 0
                        optimal_strategy = 0.8 + 0.4 * avg_competitor;
                        optimal_strategy = max(0.5, min(1.5, optimal_strategy));
                        
                        charge_amount = max_charge * optimal_strategy;
                        profiles.ess_charge(hh, t) = charge_amount / params.charging_efficiency;
                        profiles.net_load(hh, t) = base_profiles(hh, t) + profiles.ess_charge(hh, t);
                        
                        strategies(hh) = optimal_strategy;
                    end
                end
            end
            
            % Check convergence
            if max(abs(strategies - old_strategies)) < params.nash_tolerance
                break;
            end
        end
        
        % Update SOC based on final strategies
        for hh = 1:params.num_households
            soc_change = (profiles.ess_charge(hh, t) * params.charging_efficiency - profiles.ess_discharge(hh, t)) / params.ess_capacity_per_interval;
            ess_soc(hh, t+1) = max(0.1, min(0.9, ess_soc(hh, t) + soc_change));
        end
        
        profiles.strategies(:, t) = strategies;
    end
    
    profiles.peak_demand = max(mean(profiles.net_load, 1));
    profiles.total_energy = sum(profiles.net_load, 2) * params.time_step;
    profiles.cost = calculateTotalCost(profiles.net_load, params);
    
    fprintf('Game-Theoretic Auction: Peak demand = %.2f kW (Nash Equilibrium)\n', profiles.peak_demand);
end

function total_cost = calculateTotalCost(load_profiles, params)
    total_cost = zeros(params.num_households, 1);
    
    for hh = 1:params.num_households
        for t = 1:params.time_intervals
            price = params.hourly_prices(t);
            total_cost(hh) = total_cost(hh) + load_profiles(hh, t) * price * params.time_step;
        end
    end
end

function createDualAxisPlot(profiles_no_ess, profiles_sequential, profiles_vickrey, profiles_gametheory, params)
    % Create dual-axis plot with load profiles and electricity pricing
    fprintf('\nGenerating dual-axis plot with hourly electricity pricing...\n');
    
    % Time vector (1-24 hours)
    time_hours = 1:params.time_intervals;
    
    % Calculate average load profiles
    avg_no_ess = mean(profiles_no_ess.net_load, 1);
    avg_sequential = mean(profiles_sequential.net_load, 1);
    avg_vickrey = mean(profiles_vickrey.net_load, 1);
    avg_gametheory = mean(profiles_gametheory.net_load, 1);
    
    % Convert prices to cents/kWh
    price_cents = params.hourly_prices * 100;
    
    % Create figure
    figure('Position', [100, 100, 1000, 600]);
    
    % Left y-axis - Load profiles
    yyaxis left;
    h1 = plot(time_hours, avg_no_ess, 'b-', 'LineWidth', 3, 'DisplayName', 'Without ESS');
    hold on;
    h2 = plot(time_hours, avg_sequential, 'r--', 'LineWidth', 3, 'DisplayName', 'Sequential Auction');
    h3 = plot(time_hours, avg_vickrey, 'g-.', 'LineWidth', 3, 'DisplayName', 'Vickrey Auction');
    h4 = plot(time_hours, avg_gametheory, 'm:', 'LineWidth', 3, 'DisplayName', 'Game-Theoretic Auction');
    
    ylabel('Average Load (kW)', 'FontSize', 12, 'FontWeight', 'bold', 'Color', 'k');
    ylim([0, max(avg_no_ess) * 1.15]);
    set(gca, 'YColor', 'k');
    
    % Right y-axis - Electricity price
    yyaxis right;
    h5 = plot(time_hours, price_cents, 'k-', 'LineWidth', 4, 'DisplayName', 'Electricity Price');
    ylabel('Electricity Price (cents/kWh)', 'FontSize', 12, 'FontWeight', 'bold', 'Color', 'k');
    ylim([min(price_cents) * 0.8, max(price_cents) * 1.2]);
    set(gca, 'YColor', 'k');
    
    % Formatting
    xlabel('Time (hours)', 'FontSize', 12, 'FontWeight', 'bold');
    title('Load Profiles vs. Hourly Electricity Pricing (Game-Theoretic Analysis)', ...
          'FontSize', 14, 'FontWeight', 'bold');
    grid on;
    xlim([1, 24]);
    set(gca, 'XTick', 1:2:24, 'FontSize', 10);
    
    % Add price period highlighting (FIXED - using proper FaceAlpha)
    max_price = max(price_cents);
    for hour = params.peak_hours
        patch([hour-0.4, hour+0.4, hour+0.4, hour-0.4], [0, 0, max_price*1.2, max_price*1.2], ...
              'r', 'FaceAlpha', 0.15, 'EdgeColor', 'none');
    end
    
    % Create comprehensive legend
    yyaxis left; % Switch back to left for legend positioning
    legend([h1, h2, h3, h4, h5], 'Location', 'northwest', 'FontSize', 11, 'Box', 'on');
    
    % Add text annotations
    text(4, max(avg_no_ess) * 0.9, 'Off-Peak Hours', 'FontSize', 10, 'FontWeight', 'bold', ...
         'HorizontalAlignment', 'center');
    text(18, max(avg_no_ess) * 1.05, 'Peak Pricing', 'FontSize', 10, 'FontWeight', 'bold', ...
         'HorizontalAlignment', 'center', 'Color', 'red');
    
    % Add performance summary
    summary_text = sprintf('Peak Reductions:\nSequential: %.1f%%, Vickrey: %.1f%%, Game Theory: %.1f%%', ...
                          ((max(avg_no_ess) - max(avg_sequential)) / max(avg_no_ess)) * 100, ...
                          ((max(avg_no_ess) - max(avg_vickrey)) / max(avg_no_ess)) * 100, ...
                          ((max(avg_no_ess) - max(avg_gametheory)) / max(avg_no_ess)) * 100);
    
    text(15, max(avg_no_ess) * 0.7, summary_text, 'FontSize', 9, 'FontWeight', 'bold', ...
         'BackgroundColor', 'white', 'EdgeColor', 'black');
    
    fprintf('Dual-axis plot with hourly pricing generated successfully!\n');
end

function displayResults(profiles_no_ess, profiles_sequential, profiles_vickrey, profiles_gametheory, params)
    % Display comprehensive results
    fprintf('\n=== GAME-THEORETIC AUCTION ANALYSIS RESULTS ===\n\n');
    
    scenarios = {'Without ESS', 'Sequential Auction', 'Vickrey Auction', 'Game-Theoretic Auction'};
    peak_demands = [profiles_no_ess.peak_demand, profiles_sequential.peak_demand, ...
                   profiles_vickrey.peak_demand, profiles_gametheory.peak_demand];
    avg_costs = [mean(profiles_no_ess.cost), mean(profiles_sequential.cost), ...
                mean(profiles_vickrey.cost), mean(profiles_gametheory.cost)];
    total_energies = [mean(profiles_no_ess.total_energy), mean(profiles_sequential.total_energy), ...
                     mean(profiles_vickrey.total_energy), mean(profiles_gametheory.total_energy)];
    
    fprintf('%-25s | %-15s | %-12s | %-15s\n', 'Scenario', 'Peak Load (kW)', 'Avg Cost ($)', 'Energy (kWh/day)');
    fprintf('%-25s-+-%-15s-+-%-12s-+-%-15s\n', repmat('-', 1, 25), repmat('-', 1, 15), ...
            repmat('-', 1, 12), repmat('-', 1, 15));
    
    for i = 1:4
        fprintf('%-25s | %14.2f | %11.2f | %14.2f\n', scenarios{i}, peak_demands(i), avg_costs(i), total_energies(i));
    end
    
    % Performance analysis
    fprintf('\nPerformance Analysis:\n');
    fprintf('Peak Demand Reduction:\n');
    for i = 2:4
        reduction = ((peak_demands(1) - peak_demands(i)) / peak_demands(1)) * 100;
        fprintf('  %-23s: %.1f%%\n', scenarios{i}, reduction);
    end
    
    fprintf('\nCost Savings:\n');
    for i = 2:4
        savings = ((avg_costs(1) - avg_costs(i)) / avg_costs(1)) * 100;
        fprintf('  %-23s: %.1f%%\n', scenarios{i}, savings);
    end
    
    % Pricing analysis
    fprintf('\nElectricity Pricing Summary:\n');
    fprintf('  Peak price: %.1f cents/kWh\n', max(params.hourly_prices) * 100);
    fprintf('  Off-peak price: %.1f cents/kWh\n', min(params.hourly_prices) * 100);
    fprintf('  Average price: %.1f cents/kWh\n', mean(params.hourly_prices) * 100);
end

function saveResults(profiles_no_ess, profiles_sequential, profiles_vickrey, profiles_gametheory, params)
    % Save comprehensive results including pricing
    
    time_hours = (1:params.time_intervals)';
    price_cents = (params.hourly_prices * 100)'; % Convert to cents/kWh
    
    % Compile all data
    results_data = [time_hours, ...
                   mean(profiles_no_ess.net_load, 1)', ...
                   mean(profiles_sequential.net_load, 1)', ...
                   mean(profiles_vickrey.net_load, 1)', ...
                   mean(profiles_gametheory.net_load, 1)', ...
                   price_cents];
    
    headers = {'Hour', 'Without_ESS_kW', 'Sequential_kW', 'Vickrey_kW', 'GameTheory_kW', 'Price_cents_kWh'};
    
    % Create and save table
    results_table = array2table(results_data, 'VariableNames', headers);
    writetable(results_table, 'game_theory_load_profiles_with_pricing.csv');
    
    fprintf('\nResults saved to game_theory_load_profiles_with_pricing.csv\n');
    fprintf('Game-theoretic analysis completed with hourly pricing integration\n');
end
