Person.first.then { ActiveRecord::Encryption::Encryptor.new.decrypt(_1.ciphertext_for(:name)) }
